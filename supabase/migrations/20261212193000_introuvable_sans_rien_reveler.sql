-- Une ressource introuvable ne dit pas si elle existe ailleurs
--
-- Relecture de sécurité du 12 décembre 2026 :
--   - `cancel_sale` répondait « Vente introuvable » pour un identifiant
--     inexistant, et « Ferme hors de votre périmètre » pour la vente d'une
--     autre organisation : la différence révélait son existence ;
--   - `correct_feed_purchase` et `cancel_feed_purchase` posaient leur
--     `for update` avant de vérifier les droits : n'importe quel compte
--     pouvait verrouiller la dépense d'un autre client le temps d'un appel.
--
-- Les trois fonctions lisent d'abord la ligne sans verrou, répondent
-- « introuvable » à l'identique pour une ligne absente ou hors de portée,
-- vérifient le bloc de gestes, puis seulement verrouillent et relisent.
-- Le reste de chaque corps est repris à l'identique.

create or replace function public.cancel_feed_purchase(p_expense_id uuid, p_reason text, p_operation_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_expense  public.expenses%rowtype;
  v_reason   text := app.require_reason(p_reason);
  v_net      numeric;
  v_movement uuid;
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  -- Inexistante ou hors de portée : la même réponse. Les droits avant le
  -- verrou : un appelant d'une autre organisation ne bloque jamais une
  -- ligne qui n'est pas la sienne.
  select * into v_expense from public.expenses e where e.id = p_expense_id;
  if not found or app.has_farm_access(v_expense.farm_id) is not true then
    raise exception 'Dépense introuvable' using errcode = '42501';
  end if;
  perform app.require_farm_duty(v_expense.farm_id, 'expenses');

  select * into v_expense
  from public.expenses e where e.id = p_expense_id
  for update;

  select m.id into v_movement
  from public.inventory_movements m
  where m.organization_id = v_expense.organization_id
    and m.operation_id = p_operation_id;
  if found then
    return jsonb_build_object('expense_id', v_expense.id, 'movement_id', v_movement);
  end if;

  if v_expense.inventory_movement_id is null then
    raise exception 'Cette dépense n’a pas fait entrer d’aliment en stock' using errcode = '22023';
  end if;
  if v_expense.status <> 'confirmed' then
    raise exception 'Cette dépense est déjà annulée' using errcode = '22023';
  end if;

  v_net := app.movement_net_effect(v_expense.inventory_movement_id);

  if v_net > 0 then
    insert into public.inventory_movements
      (organization_id, farm_id, item_id, movement_type, quantity, occurred_on,
       expense_id, reverses_movement_id, notes, operation_id, created_by)
    values
      (v_expense.organization_id, v_expense.farm_id, v_expense.purchase_item_id,
       'adjustment_out', v_net, current_date,
       v_expense.id, v_expense.inventory_movement_id, v_reason,
       p_operation_id, v_user)
    returning id into v_movement;
  end if;

  update public.expenses
     set status = 'cancelled',
         cancellation_reason = v_reason,
         updated_by = v_user,
         updated_at = now()
   where id = v_expense.id;

  return jsonb_build_object('expense_id', v_expense.id, 'movement_id', v_movement);
end;
$fn$;

create or replace function public.cancel_sale(p_sale_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_sale     public.sales%rowtype;
  v_payments integer;
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  -- Inexistante ou hors de portée : la même réponse, pour ne rien dire
  -- des ventes d'une autre organisation.
  select * into v_sale from public.sales s where s.id = p_sale_id;
  if not found or app.has_farm_access(v_sale.farm_id) is not true then
    raise exception 'Vente introuvable' using errcode = '42501';
  end if;

  -- Les droits avant le verrou : un appelant d'une autre organisation ne
  -- bloque jamais une ligne qui n'est pas la sienne.
  perform app.require_farm_duty(v_sale.farm_id, 'sales');

  -- Deux appareils qui annulent la même vente passent l'un après l'autre,
  -- et le second relit l'état laissé par le premier.
  select * into v_sale
  from public.sales s
  where s.id = p_sale_id
  for update;

  if v_sale.status = 'cancelled' then
    return jsonb_build_object(
      'sale_id', v_sale.id,
      'cancelled_payments', 0,
      'already_cancelled', true);
  end if;

  if v_sale.status = 'reversed' then
    raise exception 'Cette vente est contre-passée : elle ne s’annule plus'
      using errcode = '22023';
  end if;

  update public.payments p
     set status = 'cancelled',
         updated_by = v_user,
         updated_at = now()
   where p.sale_id = v_sale.id
     and p.status = 'confirmed';
  get diagnostics v_payments = row_count;

  update public.sales s
     set status = 'cancelled',
         updated_by = v_user,
         updated_at = now()
   where s.id = v_sale.id;

  return jsonb_build_object(
    'sale_id', v_sale.id,
    'cancelled_payments', v_payments,
    'already_cancelled', false);
end;
$fn$;

create or replace function public.correct_feed_purchase(p_expense_id uuid, p_amount numeric, p_incurred_on date, p_package_count numeric, p_package_unit text, p_reason text, p_operation_id uuid, p_package_size numeric DEFAULT NULL::numeric, p_package_container text DEFAULT NULL::text, p_livestock_category livestock_category DEFAULT NULL::livestock_category, p_supplier text DEFAULT NULL::text, p_description text DEFAULT NULL::text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_expense  public.expenses%rowtype;
  v_unit     text;
  v_reason   text := app.require_reason(p_reason);
  v_quantity numeric;
  v_factor   numeric;
  v_net      numeric;
  v_delta    numeric;
  v_movement uuid;
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  -- Inexistante ou hors de portée : la même réponse. Les droits avant le
  -- verrou : un appelant d'une autre organisation ne bloque jamais une
  -- ligne qui n'est pas la sienne.
  select * into v_expense from public.expenses e where e.id = p_expense_id;
  if not found or app.has_farm_access(v_expense.farm_id) is not true then
    raise exception 'Dépense introuvable' using errcode = '42501';
  end if;
  perform app.require_farm_duty(v_expense.farm_id, 'expenses');

  select * into v_expense
  from public.expenses e where e.id = p_expense_id
  for update;

  select m.id into v_movement
  from public.inventory_movements m
  where m.organization_id = v_expense.organization_id
    and m.operation_id = p_operation_id;
  if found then
    return jsonb_build_object('expense_id', v_expense.id, 'movement_id', v_movement);
  end if;

  if v_expense.inventory_movement_id is null then
    raise exception 'Cette dépense n’a pas fait entrer d’aliment en stock' using errcode = '22023';
  end if;
  if v_expense.status <> 'confirmed' then
    raise exception 'Une dépense annulée ne se corrige plus' using errcode = '22023';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'Une dépense porte un montant strictement positif' using errcode = '22023';
  end if;

  select i.unit into v_unit
  from public.inventory_items i where i.id = v_expense.purchase_item_id;

  select q.quantity, q.factor into v_quantity, v_factor
  from app.feed_purchase_quantity(v_unit, p_package_count, p_package_size, p_package_unit) q;

  v_net := app.movement_net_effect(v_expense.inventory_movement_id);
  v_delta := v_quantity - v_net;
  v_movement := null;

  if v_delta <> 0 then
    insert into public.inventory_movements
      (organization_id, farm_id, item_id, movement_type, quantity, occurred_on,
       expense_id, corrects_movement_id, notes, operation_id, created_by)
    values
      (v_expense.organization_id, v_expense.farm_id, v_expense.purchase_item_id,
       case when v_delta > 0 then 'adjustment_in' else 'adjustment_out' end
         ::public.inventory_movement_type,
       abs(v_delta), current_date,
       v_expense.id, v_expense.inventory_movement_id, v_reason,
       p_operation_id, v_user)
    returning id into v_movement;
  end if;

  update public.expenses
     set amount = p_amount,
         incurred_on = p_incurred_on,
         supplier = nullif(btrim(p_supplier), ''),
         description = nullif(btrim(p_description), ''),
         livestock_category = p_livestock_category,
         purchase_quantity = v_quantity,
         package_count = p_package_count,
         package_size = p_package_size,
         package_unit = app.canonical_unit(p_package_unit),
         package_container = p_package_container,
         conversion_factor = v_factor,
         updated_by = v_user,
         updated_at = now()
   where id = v_expense.id;

  return jsonb_build_object('expense_id', v_expense.id, 'movement_id', v_movement);
end;
$fn$;
