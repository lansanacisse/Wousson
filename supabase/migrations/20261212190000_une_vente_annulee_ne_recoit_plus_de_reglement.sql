-- Une vente annulée ne reçoit plus de règlement (ADR-016, ADR-059)
--
-- Recette du 12 décembre 2026 : un règlement s'enregistrait encore sur une
-- vente annulée. `guard_payment_within_sale_total` lit le total de la
-- vente sans regarder son statut, et `sale_balances` ignore ensuite cet
-- argent : il est encaissé, mais plus aucun total ne le compte.
--
-- Un règlement confirmé exige une vente vivante, à l'insertion comme à la
-- modification (changement de vente ou retour au statut confirmé). Le
-- verrou sur la vente attend une annulation en cours (`cancel_sale` la
-- tient `for update`) et relit son statut une fois celle-ci terminée.

create or replace function app.guard_payment_on_live_sale()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_status public.financial_status;
begin
  if new.status <> 'confirmed' then
    return new;
  end if;

  select s.status into v_status
  from public.sales s
  where s.id = new.sale_id
  for no key update;

  if v_status = 'cancelled' then
    raise exception 'Cette vente est annulée : elle ne reçoit plus de règlement'
      using errcode = '23514',
            hint = 'Rétablir la vente d’abord, puis enregistrer le règlement';
  end if;

  if v_status = 'reversed' then
    raise exception 'Cette vente est contre-passée : elle ne reçoit plus de règlement'
      using errcode = '23514';
  end if;

  return new;
end;
$fn$;

comment on function app.guard_payment_on_live_sale() is
  'Refuse un règlement confirmé sur une vente annulée ou contre-passée.';

revoke all on function app.guard_payment_on_live_sale()
  from public, anon, authenticated;

-- Après `payments_subscription` et `payments_period_closed` dans l'ordre
-- alphabétique : un abonnement échu ou un mois clos se disent d'abord.
create trigger payments_within_live_sale
  before insert or update on public.payments
  for each row execute function app.guard_payment_on_live_sale();
