-- La ration suit la date de la collecte (ADR-047)
--
-- Recette du 12 décembre 2026 : une collecte déplacée du 9 au 10 laissait
-- sa ration au 9. La consommation restait comptée un jour sans collecte, et
-- le 10 n'avait rien sorti.
--
-- Quand la date (ou la ferme) d'une collecte change, dans la même
-- transaction :
--   1. chaque ration automatique de l'ancienne date reçoit son annulation
--      liée, comme à l'effacement (20261212172000) ;
--   2. la ration de la nouvelle date sort, mêmes règles qu'à la saisie :
--      plafonnée au point bas du stock, rien si une consommation existe
--      déjà ce jour-là, jamais de refus de la collecte.
--
-- L'annulation est datée de l'ancienne date, pas d'aujourd'hui : datée
-- d'aujourd'hui, le stock resterait amputé entre les deux, et le plafond
-- de la nouvelle date lirait un stock qui n'a jamais été consommé. Le mois
-- de l'ancienne date est ouvert : `enforce_period_open` l'a vérifié avant.
--
-- Les deux corps de déclencheur existants deviennent des fonctions
-- appelables avec une ferme et une date ; leur comportement ne change pas.


create or replace function app.deduct_collection_ration(
  p_organization_id uuid,
  p_farm_id         uuid,
  p_date            date
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_layers  integer;
  v_item    record;
  v_wanted  numeric;
  v_stock   numeric;
  v_qty     numeric;
begin
  v_layers := public.layers_counted_on(p_farm_id, p_date);
  if coalesce(v_layers, 0) <= 0 then
    return;
  end if;

  for v_item in
    select i.id, i.unit, i.daily_ration_per_hen
      from public.inventory_items i
     where i.farm_id = p_farm_id
       and i.is_active
       and i.category = 'feed'
       and i.livestock_category = 'layer'
       and i.daily_ration_per_hen > 0
     order by i.created_at
     for no key update
  loop
    continue when exists (
      select 1 from public.inventory_movements m
       where m.item_id = v_item.id
         and m.movement_type = 'consumption'
         and m.occurred_on = p_date
         and m.corrects_movement_id is null
         and m.reverses_movement_id is null
         and app.movement_net_effect(m.id) > 0
    );

    v_wanted := round(v_item.daily_ration_per_hen * v_layers, 3);
    v_stock := app.item_stock_low_point(v_item.id, p_date);

    v_qty := least(v_wanted, v_stock);
    continue when v_qty <= 0;

    insert into public.inventory_movements (
      organization_id, farm_id, item_id, movement_type, quantity,
      occurred_on, source, destination, notes, operation_id, created_by
    ) values (
      p_organization_id, p_farm_id, v_item.id, 'consumption', v_qty,
      p_date, 'auto_feed_ratio', 'layer',
      'Ration automatique : ' || app.french_number(v_item.daily_ration_per_hen)
        || ' ' || v_item.unit || ' × ' || v_layers || ' pondeuses'
        || case when v_qty < v_wanted
             then ', limitée au stock (' || app.french_number(v_wanted)
                  || ' ' || v_item.unit || ' prévus)'
             else '' end,
      gen_random_uuid(), (select auth.uid())
    );
  end loop;
end;
$fn$;

comment on function app.deduct_collection_ration(uuid, uuid, date) is
  'Sort la ration du jour de chaque aliment pondeuse d''une ferme, sauf '
  'consommation déjà saisie ce jour-là, plafonnée au point bas du stock '
  'à partir de ce jour (ADR-047).';

revoke all on function app.deduct_collection_ration(uuid, uuid, date)
  from public, anon, authenticated;


create or replace function app.return_collection_ration(
  p_farm_id uuid,
  p_date    date,
  p_on      date,
  p_note    text
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_movement public.inventory_movements%rowtype;
  v_net      numeric;
begin
  for v_movement in
    select m.*
      from public.inventory_movements m
     where m.farm_id = p_farm_id
       and m.source = 'auto_feed_ratio'
       and m.movement_type = 'consumption'
       and m.occurred_on = p_date
       and m.corrects_movement_id is null
       and m.reverses_movement_id is null
     order by m.created_at
     for update
  loop
    continue when exists (
      select 1 from public.inventory_movements r
       where r.reverses_movement_id = v_movement.id
    );

    v_net := app.movement_net_effect(v_movement.id);
    continue when v_net <= 0;

    insert into public.inventory_movements (
      organization_id, farm_id, item_id, movement_type, quantity,
      occurred_on, reverses_movement_id, notes, operation_id, created_by
    ) values (
      v_movement.organization_id, v_movement.farm_id, v_movement.item_id,
      'adjustment_in', v_net, p_on, v_movement.id, p_note,
      gen_random_uuid(), (select auth.uid())
    );
  end loop;
end;
$fn$;

comment on function app.return_collection_ration(uuid, date, date, text) is
  'Annule par un mouvement lié, daté de p_on, chaque ration automatique '
  'encore active sortie ce jour-là dans cette ferme (ADR-036, ADR-047).';

revoke all on function app.return_collection_ration(uuid, date, date, text)
  from public, anon, authenticated;


create or replace function app.deduct_ration_on_collection()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  -- La saisie d'un membre, pas une écriture système (import, jeu d'essai).
  if (select auth.uid()) is null then
    return new;
  end if;

  perform app.deduct_collection_ration(
    new.organization_id, new.farm_id, new.collection_date);
  return new;
end;
$fn$;


create or replace function app.return_ration_on_collection_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  perform app.return_collection_ration(
    old.farm_id, old.collection_date, current_date,
    'Collecte du ' || to_char(old.collection_date, 'DD/MM/YYYY')
      || ' effacée : ration rendue');
  return old;
end;
$fn$;


create or replace function app.move_ration_on_collection_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  perform app.return_collection_ration(
    old.farm_id, old.collection_date, old.collection_date,
    'Collecte du ' || to_char(old.collection_date, 'DD/MM/YYYY')
      || ' déplacée au ' || to_char(new.collection_date, 'DD/MM/YYYY')
      || ' : ration rendue');

  perform app.deduct_collection_ration(
    new.organization_id, new.farm_id, new.collection_date);
  return new;
end;
$fn$;

comment on function app.move_ration_on_collection_change() is
  'Quand une collecte change de date ou de ferme, rend la ration de '
  'l''ancienne date et sort celle de la nouvelle (ADR-047).';

revoke all on function app.move_ration_on_collection_change()
  from public, anon, authenticated;

create trigger egg_collections_move_ration
  after update of collection_date, farm_id on public.egg_collections
  for each row
  when ((old.collection_date is distinct from new.collection_date
         or old.farm_id is distinct from new.farm_id)
        and auth.uid() is not null and not app.is_platform_admin())
  execute function app.move_ration_on_collection_change();
