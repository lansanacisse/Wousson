-- Rembourser un ancien règlement ne coupe plus un client à jour (ADR-054)
--
-- Tout remboursement intégral ramenait `current_period_end` à maintenant,
-- même celui d'un mois passé, alors qu'un règlement plus récent couvrait la
-- période en cours. Désormais :
--
--   période remboursée déjà passée        rien ne bouge
--   un autre règlement couvre la suite    seul le temps non écoulé de
--                                         celui-ci est repris
--   aucun autre règlement                 l'accès s'arrête, comme avant
--
-- Les cas de l'essai (ADR-061) ne changent pas.

-- La période achetée par un règlement, telle que le journal l'a notée. Un
-- règlement d'avant ce journal se lit depuis sa date d'encaissement.
create function app.paid_period(p_payment public.subscription_payments)
returns table (debut timestamptz, fin timestamptz)
language sql
stable
security definer
set search_path = ''
as $fn$
  select
    coalesce(e.debut, b.fin - b.duree),
    b.fin
  from (
    select
      case p_payment.billing_interval
        when 'month' then interval '1 month'
        else interval '1 year'
      end as duree
  ) d
  left join lateral (
    select (x.payload ->> 'period_start')::timestamptz as debut,
           (x.payload ->> 'period_end')::timestamptz   as fin
    from public.subscription_events x
    where x.payment_id = p_payment.id
      and x.event_type in ('activated', 'renewed')
      and x.payload ? 'period_end'
    order by x.created_at desc
    limit 1
  ) e on true
  cross join lateral (
    select d.duree,
           coalesce(e.fin,
                    coalesce(p_payment.settled_at, p_payment.created_at)
                      + d.duree) as fin
  ) b;
$fn$;

revoke all on function app.paid_period(public.subscription_payments)
  from public, anon, authenticated;

create or replace function public.refund_subscription_payment(
  p_provider            text,
  p_provider_event_id   text,
  p_reference           text,
  p_amount              numeric default null,
  p_payload             jsonb default '{}'::jsonb,
  p_provider_payment_id text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_paiement public.subscription_payments%rowtype;
  v_integral boolean;
  v_sub      public.subscriptions%rowtype;
  v_intervalle interval;
  v_debut    timestamptz;
  v_fin      timestamptz;
  v_couvert  boolean;
begin
  if p_provider_event_id is not null and exists (
    select 1 from public.subscription_events
    where provider = p_provider and provider_event_id = p_provider_event_id
  ) then
    return jsonb_build_object('applied', false, 'reason', 'already_applied');
  end if;

  if p_reference is not null then
    select * into v_paiement
    from public.subscription_payments
    where reference = p_reference
    for update;
  elsif p_provider_payment_id is not null then
    select * into v_paiement
    from public.subscription_payments
    where provider = p_provider
      and provider_payment_id = p_provider_payment_id
    for update;
  end if;

  if v_paiement.id is null then
    return jsonb_build_object('applied', false, 'reason', 'unknown_reference');
  end if;

  if v_paiement.status <> 'succeeded' then
    return jsonb_build_object('applied', false, 'reason', 'not_settled');
  end if;

  v_integral := p_amount is null or p_amount >= v_paiement.amount;

  update public.subscription_payments
  set status = 'refunded',
      failure_reason = case when v_integral then 'refunded_full'
                            else 'refunded_partial' end,
      updated_at = now()
  where id = v_paiement.id;

  if v_integral then
    select * into v_sub
    from public.subscriptions
    where organization_id = v_paiement.organization_id
    for update;

    v_intervalle := case v_paiement.billing_interval
                      when 'month' then interval '1 month'
                      else interval '1 year'
                    end;

    if v_sub.current_period_start is not null
       and v_sub.current_period_start > now()
       and v_sub.current_period_end - v_intervalle > v_sub.current_period_start
    then
      -- Plusieurs périodes payées pendant l'essai : on retire celle du
      -- paiement remboursé, les autres restent dues au client (ADR-061).
      update public.subscriptions
      set current_period_end = v_sub.current_period_end - v_intervalle,
          updated_at = now()
      where id = v_sub.id;
    elsif v_sub.current_period_start is not null
       and v_sub.current_period_start > now()
    then
      -- Payé pendant l'essai, remboursé avant qu'il finisse : le client
      -- retrouve son essai, jusqu'à la date où sa période payée devait
      -- commencer (ADR-061).
      update public.subscriptions
      set status = 'trialing',
          current_period_end = v_sub.current_period_start,
          current_period_start = least(v_sub.created_at, now()),
          cancel_at_period_end = false,
          updated_at = now()
      where id = v_sub.id;
    else
      select c.debut, c.fin into v_debut, v_fin
      from app.paid_period(v_paiement) c;

      select exists (
        select 1
        from public.subscription_payments p
        cross join lateral app.paid_period(p) c
        where p.organization_id = v_paiement.organization_id
          and p.status = 'succeeded'
          and c.fin > now()
      ) into v_couvert;

      if v_fin <= now() then
        -- Une période déjà passée : le client a depuis payé la sienne, ou
        -- l'échéance l'a déjà arrêté. Rien à retirer.
        null;
      elsif v_couvert then
        -- Un autre règlement couvre la suite : seul le temps de celui-ci,
        -- pas encore écoulé, est repris.
        update public.subscriptions
        set current_period_end = greatest(
              now(),
              current_period_end - (v_fin - greatest(now(), v_debut))),
            updated_at = now()
        where organization_id = v_paiement.organization_id;
      else
        update public.subscriptions
        set current_period_end = least(coalesce(current_period_end, now()), now()),
            updated_at = now()
        where organization_id = v_paiement.organization_id;
      end if;
    end if;
  end if;

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     provider_event_id, amount, currency, payload)
  values
    (v_paiement.organization_id, v_paiement.subscription_id, v_paiement.id,
     'refunded', p_provider, p_provider_event_id,
     coalesce(p_amount, v_paiement.amount), v_paiement.currency,
     p_payload || jsonb_build_object('full', v_integral));

  return jsonb_build_object('applied', true, 'full_refund', v_integral);
end;
$fn$;
