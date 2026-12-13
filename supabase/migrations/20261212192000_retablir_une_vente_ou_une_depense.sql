-- Rétablir une vente ou une dépense passe par une fonction (ADR-059)
--
-- Recette du 12 décembre 2026 : « Rétablir » écrivait encore le statut par
-- `PATCH /sales` et `PATCH /expenses`, alors que l'annulation d'une vente
-- passe par `cancel_sale`. Le geste inverse prend le même chemin : droits
-- vérifiés avant tout verrou, idempotence, refus en français.
--
-- Les déclencheurs existants tiennent le reste : mois clos, abonnement,
-- stock d'œufs (ADR-046), réforme qui ressort ses bêtes (ADR-044).
-- Rétablir une vente ne rétablit pas ses règlements (ADR-059).
--
-- Un achat d'aliment annulé a rendu son stock : le rétablir ferait rentrer
-- une marchandise ressortie (ADR-036). Il se ressaisit.
--
-- Le statut d'une dépense entre au journal, comme celui d'une vente.


create or replace function public.restore_sale(p_sale_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_sale public.sales%rowtype;
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  -- Inexistante ou hors de portée : la même réponse.
  select * into v_sale from public.sales s where s.id = p_sale_id;
  if not found or app.has_farm_access(v_sale.farm_id) is not true then
    raise exception 'Vente introuvable' using errcode = '42501';
  end if;

  perform app.require_farm_duty(v_sale.farm_id, 'sales');

  select * into v_sale
  from public.sales s
  where s.id = p_sale_id
  for update;

  if v_sale.status = 'confirmed' then
    return jsonb_build_object('sale_id', v_sale.id, 'already_confirmed', true);
  end if;

  if v_sale.status <> 'cancelled' then
    raise exception 'Seule une vente annulée se rétablit' using errcode = '22023';
  end if;

  update public.sales s
     set status = 'confirmed',
         updated_by = v_user,
         updated_at = now()
   where s.id = v_sale.id;

  return jsonb_build_object('sale_id', v_sale.id, 'already_confirmed', false);
end;
$fn$;

comment on function public.restore_sale(uuid) is
  'Remet une vente annulée dans les comptes, sans ses règlements (ADR-059). '
  'Idempotente : une vente déjà confirmée est rendue telle quelle.';

revoke all on function public.restore_sale(uuid) from public, anon;
grant execute on function public.restore_sale(uuid) to authenticated;


create or replace function public.restore_expense(p_expense_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user    uuid := (select auth.uid());
  v_expense public.expenses%rowtype;
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  select * into v_expense from public.expenses e where e.id = p_expense_id;
  if not found or app.has_farm_access(v_expense.farm_id) is not true then
    raise exception 'Dépense introuvable' using errcode = '42501';
  end if;

  perform app.require_farm_duty(v_expense.farm_id, 'expenses');

  select * into v_expense
  from public.expenses e
  where e.id = p_expense_id
  for update;

  if v_expense.status = 'confirmed' then
    return jsonb_build_object('expense_id', v_expense.id, 'already_confirmed', true);
  end if;

  if v_expense.status <> 'cancelled' then
    raise exception 'Seule une dépense annulée se rétablit' using errcode = '22023';
  end if;

  if v_expense.inventory_movement_id is not null then
    raise exception 'Un achat d’aliment annulé ne se rétablit pas : enregistrez un nouvel achat'
      using errcode = '22023';
  end if;

  update public.expenses e
     set status = 'confirmed',
         updated_by = v_user,
         updated_at = now()
   where e.id = v_expense.id;

  return jsonb_build_object('expense_id', v_expense.id, 'already_confirmed', false);
end;
$fn$;

comment on function public.restore_expense(uuid) is
  'Remet une dépense annulée dans les comptes. Un achat d''aliment annulé '
  'ne se rétablit pas (ADR-036). Idempotente.';

revoke all on function public.restore_expense(uuid) from public, anon;
grant execute on function public.restore_expense(uuid) to authenticated;


create trigger expenses_audit_status
  after update of status on public.expenses
  for each row
  when (old.status is distinct from new.status
        and auth.uid() is not null and not app.is_platform_admin())
  execute function app.record_audit();
