-- La lecture de l'argent suit les blocs (#58 à #62, ADR-064)
--
--   ventes, encaissements, relances     responsable, ou bloc Ventes
--   dépenses et leurs justificatifs     responsable, ou bloc Dépenses
--   carnet des partenaires              responsable, ou l'un des deux blocs
--   marge et coût de production         responsable, ou les deux blocs
--
-- Collecte, cheptel et stocks restent lisibles par tout membre (ADR-027).

create function app.can_read_sales(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select app.has_org_role(p_organization_id, array['farm_manager']::public.org_role[])
      or app.has_duty(p_organization_id, 'sales');
$fn$;

comment on function app.can_read_sales(uuid) is 'Le responsable, ou un membre du bloc Ventes (ADR-064).';
revoke all on function app.can_read_sales(uuid) from public, anon;
grant execute on function app.can_read_sales(uuid) to authenticated;

create function app.can_read_expenses(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select app.has_org_role(p_organization_id, array['farm_manager']::public.org_role[])
      or app.has_duty(p_organization_id, 'expenses');
$fn$;

comment on function app.can_read_expenses(uuid) is 'Le responsable, ou un membre du bloc Dépenses (ADR-064).';
revoke all on function app.can_read_expenses(uuid) from public, anon;
grant execute on function app.can_read_expenses(uuid) to authenticated;

alter policy sales_select on public.sales
  using (app.has_farm_access(farm_id) and app.can_read_sales(organization_id));

alter policy payments_select on public.payments
  using (
    app.can_read_sales(organization_id)
    and exists (
      select 1 from public.sales s
      where s.id = payments.sale_id and app.has_farm_access(s.farm_id)
    )
  );

alter policy receivable_reminders_select on public.receivable_reminders
  using (app.can_read_sales(organization_id));

alter policy expenses_select on public.expenses
  using (app.has_farm_access(farm_id) and app.can_read_expenses(organization_id));

alter policy contacts_select on public.contacts
  using (
    app.can_read_sales(organization_id)
    or app.can_read_expenses(organization_id)
  );

-- Justificatifs : la pièce et son fichier suivent leur écriture.
CREATE OR REPLACE FUNCTION app.can_read_attachment_entry(p_organization_id uuid, p_kind text, p_entry_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(
    case p_kind
      when 'expenses' then app.can_read_expenses(p_organization_id) and exists (
        select 1 from public.expenses e
         where e.id = p_entry_id
           and e.organization_id = p_organization_id
           and app.has_farm_access(e.farm_id))
      when 'sales' then app.can_read_sales(p_organization_id) and exists (
        select 1 from public.sales s
         where s.id = p_entry_id
           and s.organization_id = p_organization_id
           and app.has_farm_access(s.farm_id))
      else false
    end,
    false
  );
$function$;

-- Une alerte de créance ne se crée plus pour qui ne lit pas les ventes, et
-- celles déjà reçues ne se lisent plus. Aucune n'est effacée.
CREATE OR REPLACE FUNCTION app.notification_enabled(p_user uuid, p_org uuid, p_kind notification_kind, p_channel notification_channel, p_role org_role)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(
    (select np.enabled
       from public.notification_preferences np
      where np.user_id = p_user
        and np.organization_id = p_org
        and np.kind = p_kind
        and np.channel = p_channel),
    app.notification_default(p_kind, p_channel, p_role)
  )
  -- Une créance nomme un client et un montant (ADR-064).
  and (
    p_kind <> 'receivable_overdue'
    or exists (
      select 1 from public.organization_members om
       where om.user_id = p_user
         and om.organization_id = p_org
         and om.status = 'active'
         and (om.role = 'farm_manager' or 'sales' = any (om.duties))
    )
  );
$function$;

alter policy notifications_select_own on public.notifications
  using (
    user_id = (select auth.uid())
    and dismissed_at is null
    and app.is_org_member(organization_id)
    and app.has_farm_access(farm_id)
    and (kind <> 'receivable_overdue' or app.can_read_sales(organization_id))
  );

-- LES INDICATEURS NE MENTENT PAS À QUI NE LIT QU'UNE MOITIÉ.
CREATE OR REPLACE FUNCTION public.finance_by_period(p_farm_id uuid, p_grain period_grain, p_from date, p_to date)
 RETURNS TABLE(period_start date, period_end date, currency currency_code, expenses numeric, sales numeric, collected numeric, margin numeric)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  with droits as (
    -- Hors RLS (tâche serveur), tout est lu : les chiffres sont complets.
    select not row_security_active('public.sales')
             or app.can_read_sales(f.organization_id)    as ventes,
           not row_security_active('public.expenses')
             or app.can_read_expenses(f.organization_id) as depenses
    from public.farms f
    where f.id = p_farm_id
  ),
  devises as (
    select distinct currency from public.expenses where farm_id = p_farm_id
    union
    select distinct currency from public.sales where farm_id = p_farm_id
  ),
  grille as (
    select s.period_start, s.period_end, d.currency,
           greatest(s.period_start, p_from) as du,
           least(s.period_end, p_to)        as au
    from app.period_series(p_grain, p_from, p_to) s
    cross join devises d
  ),
  montants as (
    select
      g.*,
      coalesce((
        select sum(x.amount) from public.expenses x
         where x.farm_id = p_farm_id and x.currency = g.currency
           and x.status = 'confirmed'
           and x.incurred_on between g.du and g.au
      ), 0) as expenses,
      coalesce((
        select sum(x.amount) from public.expenses x
         where x.farm_id = p_farm_id and x.currency = g.currency
           and x.status = 'confirmed'
           and x.inventory_movement_id is not null
           and x.incurred_on between g.du and g.au
      ), 0) as feed_purchases,
      coalesce((
        select sum(v.total_amount) from public.sales v
         where v.farm_id = p_farm_id and v.currency = g.currency
           and v.status = 'confirmed'
           and v.occurred_on between g.du and g.au
      ), 0) as sales,
      coalesce((
        select sum(pa.amount) from public.payments pa
          join public.sales v on v.id = pa.sale_id
         where v.farm_id = p_farm_id and pa.currency = g.currency
           and pa.status = 'confirmed'
           and pa.paid_on between g.du and g.au
      ), 0) as collected
    from grille g
  )
  select
    m.period_start,
    m.period_end,
    m.currency,
    -- NULL, ET NON ZÉRO, pour ce que l'appelant n'a pas le droit de lire :
    -- la RLS rend ses sommes vides, et une marge sans dépenses serait fausse.
    case when d.depenses then m.expenses end,
    case when d.ventes then m.sales end,
    case when d.ventes then m.collected end,
    -- Ventes moins charges : les dépenses payées hors achat d'aliment,
    -- et l'aliment au moment où il sort du stock.
    case when d.ventes and d.depenses then
      round(m.sales - (m.expenses - m.feed_purchases)
              - a.layer_value - a.chick_value, 2)
    end as margin
  from montants m
  cross join droits d
  cross join lateral app.feed_outflow_value(p_farm_id, m.du, m.au, m.currency) a
  order by m.period_start, m.currency;
$function$;

CREATE OR REPLACE FUNCTION public.production_cost_by_period(p_farm_id uuid, p_grain period_grain, p_from date, p_to date)
 RETURNS TABLE(period_start date, period_end date, currency currency_code, expenses numeric, feed_purchases numeric, feed_cost numeric, other_costs numeric, production_cost numeric, rearing_cost numeric, unvalued_feed numeric, sales numeric, operating_margin numeric, total_eggs bigint, trays_produced numeric, cost_per_tray numeric)
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  with base as (
    select
      f.period_start,
      f.period_end,
      f.currency,
      f.expenses,
      f.sales,
      f.margin,
      p.total_eggs,
      greatest(f.period_start, p_from) as du,
      least(f.period_end, p_to)        as au
    from public.finance_by_period(p_farm_id, p_grain, p_from, p_to) f
    join public.production_by_period(p_farm_id, p_grain, p_from, p_to) p
      on p.period_start = f.period_start
  ),
  calcul as (
    select b.*, d.feed_purchases, d.other_layer, d.other_chick,
           a.layer_value, a.chick_value, a.unvalued, a.unvalued_layer
    from base b
    cross join lateral (
      select
        coalesce(sum(x.amount) filter (where x.inventory_movement_id is not null), 0)
          as feed_purchases,
        coalesce(sum(x.amount) filter (
          where x.inventory_movement_id is null
            and x.livestock_category is distinct from 'chick'), 0) as other_layer,
        coalesce(sum(x.amount) filter (
          where x.inventory_movement_id is null
            and x.livestock_category = 'chick'), 0) as other_chick
      from public.expenses x
      where x.farm_id = p_farm_id
        and x.currency = b.currency
        and x.status = 'confirmed'
        and x.incurred_on between b.du and b.au
    ) d
    cross join lateral app.feed_outflow_value(p_farm_id, b.du, b.au, b.currency) a
    -- Un coût sans les dépenses serait faux : il ne se rend qu'à qui lit tout.
    where b.margin is not null
  )
  select
    c.period_start,
    c.period_end,
    c.currency,
    c.expenses,
    c.feed_purchases,
    round(c.layer_value, 2)                             as feed_cost,
    c.other_layer                                       as other_costs,
    round(c.layer_value + c.other_layer, 2)             as production_cost,
    round(c.chick_value + c.other_chick, 2)             as rearing_cost,
    c.unvalued                                          as unvalued_feed,
    c.sales,
    c.margin                                            as operating_margin,
    c.total_eggs,
    round(c.total_eggs::numeric / 30, 2)                as trays_produced,
    -- Null, et non zéro, quand rien n'a été produit, ou quand de l'aliment
    -- pondeuse est sorti sans prix : le coût n'est pas connu.
    case when c.unvalued_layer > 0 then null
         else round((c.layer_value + c.other_layer)
                      / nullif(c.total_eggs::numeric / 30, 0), 2)
    end                                                 as cost_per_tray
  from calcul c
  order by c.period_start, c.currency;
$function$;
