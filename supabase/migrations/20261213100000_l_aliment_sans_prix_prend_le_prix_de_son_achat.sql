-- L'aliment sorti sans prix prend le prix de l'achat qui suit (ADR-063)
--
-- Recette du 12 décembre 2026 : 300 kg d'aliment pondeuse sortis d'un stock
-- initial sans prix, puis un achat avec prix. Les 300 kg restaient sans prix
-- pour toujours. Une sortie qui n'a aucun coût moyen à sa date prend
-- désormais le prix unitaire de la première entrée valorisée qui la suit,
-- même article. Sans entrée qui suit, elle reste sans prix.
--
-- Un mois clos ne bouge pas (ADR-016) : ses sorties n'empruntent qu'à ce qui
-- était enregistré à sa clôture, et un mois clos avant cette migration garde
-- la règle d'alors.
--
-- Les signatures ne changent pas : `finance_by_period` et
-- `production_cost_by_period` lisent la nouvelle valorisation telles quelles.


-- La règle d'emprunt du mois clos lit `created_at` : il ne doit pas venir du
-- client. Aucune policy ne permet de modifier un mouvement ; seule
-- l'insertion est à tenir.
create function app.movement_created_at_by_server()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  new.created_at := now();
  return new;
end;
$fn$;

create trigger inventory_movements_created_at_by_server
  before insert on public.inventory_movements
  for each row execute function app.movement_created_at_by_server();

revoke all on function app.movement_created_at_by_server() from public, anon, authenticated;


-- Instant où la règle est entrée en vigueur, figé à l'application de la
-- migration. Un mois clos avant lui garde ses sorties sans prix à zéro.
do $do$
begin
  execute format(
    $sql$
      create function app.next_entry_price_since()
      returns timestamptz
      language sql
      immutable
      set search_path = ''
      as $b$select %L::timestamptz$b$
    $sql$,
    now());
end;
$do$;

comment on function app.next_entry_price_since() is
  'Instant d''application de l''ADR-063. Un mois clos avant lui ne prend '
  'pas le prix de l''achat qui suit.';


create function app.item_next_unit_cost(
  p_item_id  uuid,
  p_after    date,
  p_currency public.currency_code,
  p_known_at timestamptz
)
returns numeric
language sql
stable
security invoker
set search_path = ''
as $fn$
  with entrees as (
    select o.id, o.unit_cost, o.occurred_on, o.created_at,
           sum(case when m.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
                    then m.quantity else -m.quantity end) as net
    from public.inventory_movements m
    join public.inventory_movements o
      on o.id = coalesce(m.corrects_movement_id, m.reverses_movement_id, m.id)
    where o.item_id = p_item_id
      and o.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
      and o.unit_cost is not null
      and o.currency = p_currency
      and o.occurred_on > p_after
      and (p_known_at is null or m.created_at <= p_known_at)
    group by o.id, o.unit_cost, o.occurred_on, o.created_at
  )
  select e.unit_cost
  from entrees e
  where e.net > 0
  order by e.occurred_on, e.created_at, e.id
  limit 1;
$fn$;

comment on function app.item_next_unit_cost(uuid, date, public.currency_code, timestamptz) is
  'Prix unitaire de la première entrée valorisée d''un article après une '
  'date, nette de ses corrections. Avec p_known_at, seuls comptent les '
  'mouvements enregistrés jusque-là. Null si aucune.';

revoke all on function app.item_next_unit_cost(uuid, date, public.currency_code, timestamptz)
  from public, anon;
grant execute on function app.item_next_unit_cost(uuid, date, public.currency_code, timestamptz)
  to authenticated;
revoke all on function app.next_entry_price_since() from public, anon;
grant execute on function app.next_entry_price_since() to authenticated;


-- Reprise de 20261212173000, seule la colonne `cout` change.
create or replace function app.feed_outflow_value(
  p_farm_id  uuid,
  p_from     date,
  p_to       date,
  p_currency public.currency_code
)
returns table (
  layer_value    numeric,
  chick_value    numeric,
  unvalued       numeric,
  unvalued_layer numeric
)
language sql
stable
security invoker
set search_path = ''
as $fn$
  with sorties as (
    select
      o.occurred_on,
      o.item_id,
      c.closed_at,
      coalesce(
        case o.destination
          when 'layer' then 'layer'::public.livestock_category
          when 'chick' then 'chick'::public.livestock_category
        end,
        case when o.destination is null then i.livestock_category end
      ) as category,
      case when (m.movement_type in ('purchase', 'adjustment_in', 'transfer_in'))
              = (o.movement_type in ('purchase', 'adjustment_in', 'transfer_in'))
        then m.quantity else -m.quantity end as signed_quantity
    from public.inventory_movements m
    join public.inventory_movements o
      on o.id = coalesce(m.corrects_movement_id, m.reverses_movement_id, m.id)
    join public.inventory_items i on i.id = o.item_id
    left join public.period_closures c
      on c.farm_id = o.farm_id
     and c.period_month = date_trunc('month', o.occurred_on::timestamp)::date
    where m.farm_id = p_farm_id
      and i.category = 'feed'
      and o.movement_type in ('consumption', 'loss')
      and o.occurred_on between p_from and p_to
  ),
  valorisees as (
    select s.category, s.signed_quantity,
           coalesce(
             app.item_unit_cost(s.item_id, s.occurred_on, p_currency),
             case
               when s.closed_at is null then
                 app.item_next_unit_cost(s.item_id, s.occurred_on, p_currency, null)
               when s.closed_at >= app.next_entry_price_since() then
                 app.item_next_unit_cost(s.item_id, s.occurred_on, p_currency, s.closed_at)
             end
           ) as cout
    from sorties s
  )
  select
    coalesce(sum(v.signed_quantity * coalesce(v.cout, 0))
               filter (where v.category is distinct from 'chick'), 0),
    coalesce(sum(v.signed_quantity * coalesce(v.cout, 0))
               filter (where v.category = 'chick'), 0),
    coalesce(sum(v.signed_quantity) filter (where v.cout is null), 0),
    coalesce(sum(v.signed_quantity) filter (
               where v.cout is null and v.category is distinct from 'chick'), 0)
  from valorisees v;
$fn$;

comment on function app.feed_outflow_value(uuid, date, date, public.currency_code) is
  'Aliment consommé ou perdu sur la fenêtre, valorisé au coût moyen '
  'pondéré, ou à défaut au prix de la première entrée valorisée qui suit '
  '(ADR-063) : part pondeuses et commune, part poussins, quantité sortie '
  'sans aucun prix, et sa part pondeuses et commune.';
