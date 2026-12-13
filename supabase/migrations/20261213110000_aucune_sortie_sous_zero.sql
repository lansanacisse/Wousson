-- Aucune écriture du cheptel ne fait passer l'effectif sous zéro
--
-- Seuls la mise en ponte, la vente de réforme et les gestes sur un arrivage
-- contrôlaient le point bas. Une mortalité ou une réforme insérée
-- directement passait, même au-delà de l'effectif, et une sortie datée du
-- passé pouvait rendre négatif un jour ultérieur. Le transfert, lui, ne
-- regardait que l'effectif d'aujourd'hui.
--
-- Le contrôle porte désormais sur le résultat, quel que soit le type
-- d'événement : après une insertion, une modification ou un effacement, le
-- point bas de chaque couple (ferme, catégorie) touché, à partir de la plus
-- ancienne date concernée, ne devient pas négatif. Comme
-- `assert_population_not_negative`, il ne refuse pas ce qui n'aggrave pas
-- un historique déjà négatif. L'administration de la plateforme passe
-- outre, comme pour l'effacement d'un arrivage (ADR-037).
--
-- Le contrôle se fait APRÈS l'instruction : un effacement de toute une
-- ferme se juge sur son résultat, pas ligne à ligne.
--
-- Deux écritures simultanées sur une ferme ne passent pas ensemble : avant
-- d'écrire, chaque ligne verrouille ses fermes, dans un ordre fixe, une
-- fois l'accès vérifié.


create function app.lock_farm_population(p_farm_id uuid)
returns void
language sql
volatile
set search_path = ''
as $fn$
  select pg_advisory_xact_lock(
    hashtextextended('livestock_events:' || p_farm_id::text, 0));
$fn$;

comment on function app.lock_farm_population(uuid) is
  'Sérialise les écritures du cheptel d''une ferme jusqu''à la fin de la '
  'transaction.';

revoke all on function app.lock_farm_population(uuid) from public, anon, authenticated;


-- Effet d'un événement sur l'effectif de sa catégorie.
create function app.livestock_event_delta(
  p_type      public.flock_event_type,
  p_quantity  integer,
  p_cancelled timestamptz
)
returns integer
language sql
immutable
set search_path = ''
as $fn$
  select case
    when p_cancelled is not null then 0
    when p_type in ('arrival', 'transfer_in', 'laying_start_in') then p_quantity
    else -p_quantity
  end;
$fn$;

revoke all on function app.livestock_event_delta(public.flock_event_type, integer, timestamptz)
  from public, anon, authenticated;


-- Le contrôle s'applique-t-il à cette ferme ? Pas à la plateforme ; pas à
-- une ferme hors du périmètre de l'appelant, que RLS refuse de toute façon
-- et dont l'effectif ne s'annonce pas dans un message.
create function app.population_guarded(p_farm_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select (select auth.uid()) is null
      or (not app.is_platform_admin() and app.has_farm_access(p_farm_id));
$fn$;

revoke all on function app.population_guarded(uuid) from public, anon, authenticated;


-- Avant d'écrire : verrouiller les fermes touchées.
create function app.lock_population_write()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_fermes uuid[];
begin
  if tg_op = 'UPDATE'
     and old.farm_id = new.farm_id and old.category = new.category
     and old.event_type = new.event_type and old.quantity = new.quantity
     and old.occurred_on = new.occurred_on
     and old.cancelled_at is not distinct from new.cancelled_at then
    return new;
  end if;

  select array_agg(distinct f order by f) into v_fermes
  from unnest(array[
    case when tg_op <> 'INSERT' then old.farm_id end,
    case when tg_op <> 'DELETE' then new.farm_id end
  ]) f
  where f is not null and app.population_guarded(f);

  if v_fermes is not null then
    perform app.lock_farm_population(f) from unnest(v_fermes) f;
  end if;

  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end;
$fn$;

revoke all on function app.lock_population_write() from public, anon, authenticated;


-- Point bas après l'écriture, et ce qu'il était avant, d'un couple
-- (ferme, catégorie) à partir de `p_from`. L'état en base est celui
-- d'après ; l'état d'avant s'obtient en retirant l'effet de la nouvelle
-- ligne et en rendant celui de l'ancienne.
create function app.population_floor_change(
  p_farm_id   uuid,
  p_category  public.livestock_category,
  p_from      date,
  p_old_on    date,
  p_old_delta integer,
  p_new_on    date,
  p_new_delta integer,
  out low_after     integer,
  out low_after_day date,
  out low_before    integer,
  out low_from_new  integer
)
language sql
stable
security definer
set search_path = ''
as $fn$
  with jours as (
    select p_from as jour
    union select p_old_on where p_old_on is not null
    union select p_new_on where p_new_on is not null
    union
    select distinct e.occurred_on
      from public.livestock_events e
     where e.farm_id = p_farm_id
       and e.category = p_category
       and e.occurred_on >= p_from
  ),
  effectifs as (
    select j.jour,
           public.farm_population_at(p_farm_id, j.jour, p_category) as apres
    from jours j
  ),
  comparaison as (
    select e.jour, e.apres,
           e.apres
             + case when e.jour >= p_old_on then p_old_delta else 0 end
             - case when e.jour >= p_new_on then p_new_delta else 0 end as avant
    from effectifs e
  )
  select
    (select c.apres from comparaison c order by c.apres, c.jour limit 1),
    (select c.jour from comparaison c order by c.apres, c.jour limit 1),
    (select min(c.avant) from comparaison c),
    (select min(c.apres) from comparaison c where c.jour >= p_new_on);
$fn$;

revoke all on function app.population_floor_change(
  uuid, public.livestock_category, date, date, integer, date, integer)
  from public, anon, authenticated;


-- Après l'instruction : le point bas de chaque couple touché.
create function app.check_population_floor()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_old_delta integer := 0;
  v_new_delta integer := 0;
  v_couple    record;
  v_bas       record;
  v_same      boolean;
begin
  if tg_op = 'UPDATE'
     and old.farm_id = new.farm_id and old.category = new.category
     and old.event_type = new.event_type and old.quantity = new.quantity
     and old.occurred_on = new.occurred_on
     and old.cancelled_at is not distinct from new.cancelled_at then
    return null;
  end if;

  if tg_op <> 'INSERT' then
    v_old_delta := app.livestock_event_delta(old.event_type, old.quantity, old.cancelled_at);
  end if;
  if tg_op <> 'DELETE' then
    v_new_delta := app.livestock_event_delta(new.event_type, new.quantity, new.cancelled_at);
  end if;

  v_same := tg_op = 'UPDATE'
        and old.farm_id = new.farm_id and old.category = new.category;

  for v_couple in
    -- L'ancienne ligne retirée de son couple, la nouvelle ajoutée au sien.
    select o.farm_id, o.category,
           o.occurred_on as old_on, v_old_delta as old_delta,
           case when v_same then new.occurred_on end as new_on,
           case when v_same then v_new_delta else 0 end as new_delta,
           false as is_new
      from (select old.farm_id, old.category, old.occurred_on) o
     where tg_op <> 'INSERT'
    union all
    select n.farm_id, n.category, null, 0, n.occurred_on, v_new_delta, true
      from (select new.farm_id, new.category, new.occurred_on) n
     where tg_op <> 'DELETE' and not v_same
  loop
    continue when not app.population_guarded(v_couple.farm_id);

    select * into v_bas
    from app.population_floor_change(
      v_couple.farm_id, v_couple.category,
      least(coalesce(v_couple.old_on, v_couple.new_on),
            coalesce(v_couple.new_on, v_couple.old_on)),
      v_couple.old_on, v_couple.old_delta,
      v_couple.new_on, v_couple.new_delta);

    continue when v_bas.low_after >= least(v_bas.low_before, 0);

    -- Une sortie saisie : dire combien elle pouvait retirer.
    if tg_op <> 'DELETE' and v_new_delta < 0 and v_couple.new_on is not null then
      if v_couple.category = 'chick' then
        raise exception 'La ferme ne compte que % poussins disponibles à partir du %',
          greatest(v_bas.low_from_new - v_new_delta, 0),
          to_char(new.occurred_on, 'DD/MM/YYYY')
          using errcode = '23514';
      end if;
      raise exception 'La ferme ne compte que % pondeuses disponibles à partir du %',
        greatest(v_bas.low_from_new - v_new_delta, 0),
        to_char(new.occurred_on, 'DD/MM/YYYY')
        using errcode = '23514';
    end if;

    -- Tout autre geste : le même refus que les gardes de l'ADR-037.
    if v_couple.category = 'chick' then
      raise exception 'L’effectif des poussins passerait à % le %',
        v_bas.low_after, to_char(v_bas.low_after_day, 'DD/MM/YYYY')
        using errcode = '23514';
    end if;
    raise exception 'L’effectif des pondeuses passerait à % le %',
      v_bas.low_after, to_char(v_bas.low_after_day, 'DD/MM/YYYY')
      using errcode = '23514';
  end loop;

  return null;
end;
$fn$;

revoke all on function app.check_population_floor() from public, anon, authenticated;

-- « po » après « pe » : la date future et la période close ont déjà parlé.
create trigger livestock_events_population_lock
  before insert or update or delete on public.livestock_events
  for each row execute function app.lock_population_write();

-- Après « arrival_delete_population » : sur l'effacement d'un arrivage, la
-- garde de l'ADR-037 parle la première, avec le même message.
create trigger livestock_events_population_floor
  after insert or update or delete on public.livestock_events
  for each row execute function app.check_population_floor();


-- Le transfert lit le point bas à partir de sa date, et verrouille les
-- deux fermes dans un ordre fixe pour que deux transferts croisés ne
-- s'attendent pas l'un l'autre. Reprise de 20261212195000.
CREATE OR REPLACE FUNCTION public.record_farm_transfer(p_from_farm uuid, p_to_farm uuid, p_quantity integer, p_occurred_on date, p_operation_id uuid, p_notes text DEFAULT NULL::text, p_category livestock_category DEFAULT 'layer'::livestock_category)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user  uuid := (select auth.uid());
  v_org   uuid;
  v_group uuid := gen_random_uuid();
  v_present integer;
  v_existing public.livestock_events%rowtype;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  if p_from_farm = p_to_farm then
    raise exception 'Une ferme ne se transfère pas à elle-même'
      using errcode = '22023';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'La quantité transférée doit être positive'
      using errcode = '22023';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  -- Le responsable par son role, les autres par le bloc Collecte
  -- (ADR-027).
  if v_org is null
     or not (app.has_org_role(v_org, array['farm_manager']::public.org_role[])
             or app.has_duty(v_org, 'collection')) then
    raise exception 'Ce geste n’appartient pas à votre rôle'
      using errcode = '42501';
  end if;

  if not (p_from_farm = any (app.current_user_farm_ids())) then
    raise exception 'Ferme d’origine hors de votre périmètre'
      using errcode = '42501';
  end if;

  if not exists (
    select 1 from public.farms f
    where f.id = p_to_farm and f.organization_id = v_org
  ) then
    raise exception 'Ferme de destination inconnue dans votre organisation'
      using errcode = '42501';
  end if;

  select * into v_existing
  from public.livestock_events e
  where e.organization_id = v_org
    and e.operation_id = p_operation_id
  limit 1;

  if found then
    return jsonb_build_object(
      'transfer_group_id', v_existing.transfer_group_id,
      'created', false
    );
  end if;

  perform app.lock_farm_population(least(p_from_farm, p_to_farm));
  perform app.lock_farm_population(greatest(p_from_farm, p_to_farm));

  -- ON N'ENVOIE PAS PLUS DE BETES QU'IL N'Y EN A, NI CE JOUR-LA, NI APRES.
  select l.low_count into v_present
  from app.population_low_point(p_from_farm, p_category, p_occurred_on) l;

  if coalesce(v_present, 0) < p_quantity then
    if p_category = 'chick' then
      raise exception 'La ferme ne compte que % poussins disponibles à partir du %',
        greatest(coalesce(v_present, 0), 0), to_char(p_occurred_on, 'DD/MM/YYYY')
        using errcode = '22023';
    end if;
    raise exception 'La ferme ne compte que % pondeuses disponibles à partir du %',
      greatest(coalesce(v_present, 0), 0), to_char(p_occurred_on, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;

  insert into public.livestock_events
    (organization_id, farm_id, category, event_type, quantity, occurred_on,
     transfer_group_id, counterpart_farm_id, notes, operation_id, created_by)
  values
    (v_org, p_from_farm, p_category, 'transfer_out', p_quantity, p_occurred_on,
     v_group, p_to_farm, p_notes, p_operation_id, v_user),
    (v_org, p_to_farm, p_category, 'transfer_in', p_quantity, p_occurred_on,
     v_group, p_from_farm, p_notes, gen_random_uuid(), v_user);

  return jsonb_build_object('transfer_group_id', v_group, 'created', true);
end;
$function$;
