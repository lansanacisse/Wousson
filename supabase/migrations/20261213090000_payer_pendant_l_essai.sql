-- Payer pendant l'essai ne fait rien perdre (ADR-061).
--
-- Avant : un client en essai qui payait voyait son abonnement commencer le
-- jour du paiement, et perdait ses jours d'essai restants. Désormais l'essai
-- court jusqu'à son terme et la première période payée commence à sa fin :
-- statut `active`, `current_period_start` future, `current_period_end` =
-- fin d'essai + une période. Après l'essai, rien ne change.
--
-- Deux fonctions, aucune colonne :
-- 1. settle_subscription_payment fixe la période (la base seule décide) ;
-- 2. refund_subscription_payment : un remboursement total d'une période qui
--    n'a pas commencé rend le client à son essai. L'ancien code ramenait la
--    fin à now() sous un début futur, ce que subscriptions_period_order
--    refuse.

create or replace function public.settle_subscription_payment(
  p_provider                 text,
  p_provider_event_id        text,
  p_reference                text,
  p_provider_payment_id      text default null,
  p_amount                   numeric default null,
  p_currency                 public.currency_code default null,
  p_payload                  jsonb default '{}'::jsonb,
  p_period_end               timestamptz default null,
  p_provider_subscription_id text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_paiement  public.subscription_payments%rowtype;
  v_sub       public.subscriptions%rowtype;
  v_apres     public.subscriptions%rowtype;
  v_intervalle interval;
  v_fin       timestamptz;
  v_echec     text;
  v_essai     boolean;
  v_en_cours  boolean;
  v_debut     timestamptz;
begin
  if p_provider_event_id is not null and exists (
    select 1 from public.subscription_events
    where provider = p_provider and provider_event_id = p_provider_event_id
  ) then
    return jsonb_build_object('applied', false, 'reason', 'already_applied');
  end if;

  select * into v_paiement
  from public.subscription_payments
  where reference = p_reference
  for update;

  if not found then
    return jsonb_build_object('applied', false, 'reason', 'unknown_reference');
  end if;

  if v_paiement.provider <> p_provider then
    return jsonb_build_object('applied', false, 'reason', 'provider_mismatch');
  end if;

  if v_paiement.status in ('succeeded', 'refunded') then
    return jsonb_build_object('applied', false, 'reason', 'already_settled');
  end if;

  -- Un statut `cancelled`, `expired` ou `failed` ne ferme pas la porte :
  -- l'argent est chez le fournisseur, l'abandon n'a pas pu l'arrêter.

  if p_currency is not null and p_currency <> v_paiement.currency then
    v_echec := 'currency_mismatch';
  elsif p_amount is not null and p_amount < v_paiement.amount then
    v_echec := 'amount_insufficient';
  end if;

  if v_echec is not null then
    update public.subscription_payments
    set status = 'failed', failure_reason = v_echec, updated_at = now()
    where id = v_paiement.id;

    insert into public.subscription_events
      (organization_id, subscription_id, payment_id, event_type, provider,
       provider_event_id, amount, currency, payload)
    values
      (v_paiement.organization_id, v_paiement.subscription_id, v_paiement.id,
       'payment_failed', p_provider, p_provider_event_id,
       p_amount, coalesce(p_currency, v_paiement.currency),
       p_payload || jsonb_build_object('reason', v_echec,
                                       'expected_amount', v_paiement.amount,
                                       'expected_currency', v_paiement.currency));

    return jsonb_build_object('applied', false, 'reason', v_echec);
  end if;

  select * into v_sub
  from public.subscriptions
  where organization_id = v_paiement.organization_id
  for update;

  v_intervalle := case v_paiement.billing_interval
                    when 'month' then interval '1 month'
                    else interval '1 year'
                  end;

  -- L'essai de Wousson ne se perd pas (ADR-061). Payé pendant l'essai,
  -- l'abonnement commence quand l'essai finit : début futur, fin = fin
  -- d'essai + une période. Ni le client ni le fournisseur ne dictent la
  -- date, la base seule la fixe. Payé après l'essai, il commence au paiement.
  v_essai := v_sub.id is null or v_sub.status = 'trialing';
  v_en_cours := v_sub.status = 'trialing'
                and v_sub.current_period_end is not null
                and v_sub.current_period_end > now();

  -- Une facture rejouée tard ne raccourcit jamais une période déjà payée.
  v_fin := case
    when v_en_cours then v_sub.current_period_end + v_intervalle
    when v_essai and p_period_end is not null then p_period_end
    when v_essai then now() + v_intervalle
    when p_period_end is not null then
      greatest(p_period_end, coalesce(v_sub.current_period_end, p_period_end))
    else
      greatest(now(), coalesce(v_sub.current_period_end, now())) + v_intervalle
  end;

  v_debut := case when v_en_cours then v_sub.current_period_end
                  else v_fin - v_intervalle end;

  insert into public.subscriptions
    (organization_id, plan_id, status, current_period_start,
     current_period_end, cancelled_at, cancel_at_period_end,
     provider, provider_subscription_id)
  values
    (v_paiement.organization_id, v_paiement.plan_id, 'active',
     v_debut, v_fin, null, false,
     p_provider, p_provider_subscription_id)
  on conflict (organization_id) do update
    set plan_id = excluded.plan_id,
        status = 'active',
        current_period_start = case
          when v_essai then excluded.current_period_start
          else coalesce(public.subscriptions.current_period_start,
                        excluded.current_period_start)
        end,
        current_period_end = excluded.current_period_end,
        cancelled_at = null,
        cancel_at_period_end = false,
        provider = excluded.provider,
        provider_subscription_id = coalesce(
          excluded.provider_subscription_id,
          public.subscriptions.provider_subscription_id),
        updated_at = now()
  returning * into v_apres;

  update public.subscription_payments
  set status = 'succeeded',
      settled_at = now(),
      subscription_id = v_apres.id,
      provider_payment_id = coalesce(p_provider_payment_id, provider_payment_id),
      failure_reason = null,
      metadata = metadata || jsonb_strip_nulls(jsonb_build_object(
        'invoice_url', p_payload ->> 'invoice_url')),
      updated_at = now()
  where id = v_paiement.id;

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     provider_event_id, amount, currency, payload)
  values
    (v_paiement.organization_id, v_apres.id, v_paiement.id,
     'payment_succeeded', p_provider, p_provider_event_id,
     v_paiement.amount, v_paiement.currency,
     p_payload || jsonb_build_object(
       'reference', v_paiement.reference,
       'previous_status', v_paiement.status));

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     amount, currency, payload)
  values
    (v_paiement.organization_id, v_apres.id, v_paiement.id,
     case when v_paiement.payment_type = 'subscription_initial'
          then 'activated' else 'renewed' end,
     p_provider, v_paiement.amount, v_paiement.currency,
     jsonb_build_object('period_end', v_fin, 'period_start', v_debut,
                        'trial_kept', v_en_cours));

  return jsonb_build_object(
    'applied',            true,
    'organization_id',    v_paiement.organization_id,
    'subscription_id',    v_apres.id,
    'payment_id',         v_paiement.id,
    'current_period_start', v_debut,
    'current_period_end', v_fin
  );
end;
$fn$;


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
      update public.subscriptions
      set current_period_end = least(coalesce(current_period_end, now()), now()),
          updated_at = now()
      where organization_id = v_paiement.organization_id;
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

revoke all on function public.settle_subscription_payment(text, text, text, text, numeric, public.currency_code, jsonb, timestamptz, text)
  from public, anon, authenticated;
grant execute on function public.settle_subscription_payment(text, text, text, text, numeric, public.currency_code, jsonb, timestamptz, text)
  to service_role;

revoke all on function public.refund_subscription_payment(text, text, text, numeric, jsonb, text)
  from public, anon, authenticated;
grant execute on function public.refund_subscription_payment(text, text, text, numeric, jsonb, text)
  to service_role;
