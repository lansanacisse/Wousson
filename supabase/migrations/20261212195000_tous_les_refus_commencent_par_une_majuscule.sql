-- Tous les refus commencent par une majuscule
--
-- Un message levé par une fonction PostgreSQL s'affiche tel quel chez le
-- client (`user_message.dart`). La migration 20261212174000 a repris le
-- stock et les ventes ; la recette du 12 décembre 2026 en a trouvé
-- d'autres : « authentification requise », « période close : … »,
-- « ferme hors de votre périmètre ».
--
-- Chaque fonction ci-dessous est recréée à l'identique de sa dernière
-- version (texte relu dans le catalogue de PostgreSQL), seule l'initiale
-- de ses messages change. Les indications (`hint`) ne s'affichent pas et
-- restent telles quelles.
--
-- 72 fonctions, 107 messages.

-- app.assert_organization_currency()
CREATE OR REPLACE FUNCTION app.assert_organization_currency()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_currency text;
begin
  if new.currency is null then
    return new;
  end if;

  select o.default_currency
    into v_currency
  from public.organizations o
  where o.id = new.organization_id
  for share;

  -- Organisation introuvable : la cle etrangere le dira.
  if v_currency is not null and v_currency <> new.currency then
    raise exception 'La devise de l’organisation est % : rechargez l’application avant d’enregistrer ce montant',
      v_currency
      using errcode = '23514';
  end if;

  return new;
end;
$function$;

-- app.assert_period_open(p_farm_id uuid, p_day date)
CREATE OR REPLACE FUNCTION app.assert_period_open(p_farm_id uuid, p_day date)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if p_farm_id is null or p_day is null then
    return;
  end if;

  -- LA SUPPRESSION DEFINITIVE PASSE OUTRE, ET ELLE SEULE.
  -- `app.purge_farm_contents` relabellise les transferts entrants de la
  -- ferme qui disparait, y compris dans un mois clos de la ferme qui
  -- reste. Sans cette sortie, supprimer une ferme echouerait des qu'une
  -- autre a clos un mois.
  --
  -- Ce n'est pas une breche : l'ADR-004 refuse a la plateforme tout acces
  -- RLS aux donnees d'exploitation, et aucune policy ne lui ouvre ces six
  -- tables. Elle n'atteint ces lignes que par les fonctions de
  -- suppression, deja reservees.
  if app.is_platform_admin() then
    return;
  end if;

  if app.period_is_closed(p_farm_id, p_day) then
    raise exception
      'Période close : % est clôturé pour cette ferme, plus aucune saisie '
      'ni correction n''y entre',
      to_char(p_day, 'MM/YYYY')
      using errcode = '22023';
  end if;
end;
$function$;

-- app.assert_population_not_negative(p_farm_id uuid, p_category livestock_category, p_from date, p_floor integer)
CREATE OR REPLACE FUNCTION app.assert_population_not_negative(p_farm_id uuid, p_category livestock_category, p_from date, p_floor integer DEFAULT 0)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_low record;
begin
  select * into v_low from app.population_low_point(p_farm_id, p_category, p_from);

  if v_low.low_count >= least(p_floor, 0) then
    return;
  end if;

  if p_category = 'chick' then
    raise exception 'L’effectif des poussins passerait à % le %',
      v_low.low_count, to_char(v_low.low_day, 'DD/MM/YYYY')
      using errcode = '23514';
  end if;

  raise exception 'L’effectif des pondeuses passerait à % le %',
    v_low.low_count, to_char(v_low.low_day, 'DD/MM/YYYY')
    using errcode = '23514';
end;
$function$;

-- app.assign_movement_voucher_number()
CREATE OR REPLACE FUNCTION app.assign_movement_voucher_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if new.voucher_number is not null then
    raise exception 'Le numéro de bon est attribué par le serveur'
      using errcode = '22023';
  end if;

  new.voucher_number := app.next_document_number(
    new.organization_id,
    case
      when new.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
        then 'entry_voucher'::public.document_kind
      else 'exit_voucher'::public.document_kind
    end,
    extract(year from new.occurred_on)::integer);

  return new;
end;
$function$;

-- app.assign_payment_receipt_number()
CREATE OR REPLACE FUNCTION app.assign_payment_receipt_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if tg_op = 'INSERT' and new.receipt_number is not null then
    raise exception 'Le numéro de reçu est attribué par le serveur'
      using errcode = '22023';
  end if;

  if tg_op = 'UPDATE'
     and new.receipt_number is distinct from old.receipt_number then
    raise exception 'Le numéro d’une pièce émise ne se modifie pas'
      using errcode = '22023';
  end if;

  if new.status = 'confirmed' and new.receipt_number is null then
    new.receipt_number := app.next_document_number(
      new.organization_id,
      'receipt',
      extract(year from new.paid_on)::integer);
  end if;

  return new;
end;
$function$;

-- app.assign_sale_document_number()
CREATE OR REPLACE FUNCTION app.assign_sale_document_number()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if tg_op = 'INSERT' and new.document_number is not null then
    raise exception 'Le numéro de facture est attribué par le serveur'
      using errcode = '22023';
  end if;

  if tg_op = 'UPDATE'
     and new.document_number is distinct from old.document_number then
    raise exception 'Le numéro d’une pièce émise ne se modifie pas'
      using errcode = '22023';
  end if;

  if new.status = 'confirmed' and new.document_number is null then
    new.document_number := app.next_document_number(
      new.organization_id,
      'invoice',
      extract(year from new.occurred_on)::integer);
  end if;

  return new;
end;
$function$;

-- app.create_own_organization_core(p_name text, p_farm_name text, p_operation_id uuid, p_duties member_duty[])
CREATE OR REPLACE FUNCTION app.create_own_organization_core(p_name text, p_farm_name text, p_operation_id uuid, p_duties member_duty[] DEFAULT NULL::member_duty[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user      uuid := (select auth.uid());
  v_confirmed timestamptz;
  v_existing  public.organizations%rowtype;
  v_org       uuid;
  v_farm      uuid;
  v_slug      text;
  v_plan      public.plans%rowtype;
  v_sub       uuid;
  v_end       timestamptz;
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  if p_operation_id is null then
    raise exception 'Identifiant d’opération manquant' using errcode = '22023';
  end if;

  -- IDEMPOTENCE AVANT TOUT. Le rejeu d'une creation reussie trouverait
  -- sinon une appartenance active et refuserait, alors que l'organisation
  -- demandee existe : la reponse perdue deviendrait une erreur.
  select * into v_existing
  from public.organizations o
  where o.creation_operation_id = p_operation_id
    and o.created_by = v_user;

  if found then
    return jsonb_build_object(
      'organization_id', v_existing.id,
      'organization_name', v_existing.name,
      'farm_id', (select f.id from public.farms f
                   where f.organization_id = v_existing.id
                   order by f.created_at limit 1),
      'created', false
    );
  end if;

  select u.email_confirmed_at into v_confirmed
  from auth.users u where u.id = v_user;

  if v_confirmed is null then
    raise exception 'L’adresse de ce compte n’est pas confirmée'
      using errcode = '42501';
  end if;

  if app.legal_pending(v_user) then
    raise exception 'Acceptez d’abord les conditions d’utilisation'
      using errcode = '42501';
  end if;

  if app.is_platform_admin() then
    raise exception 'Un compte de l’équipe Wousson ne crée pas d’organisation cliente'
      using errcode = '42501';
  end if;

  -- Un compte, une organisation : ce que `current_user_context` suppose.
  if exists (
    select 1 from public.organization_members om
    where om.user_id = v_user and om.status = 'active'
  ) then
    raise exception 'Ce compte appartient déjà à une organisation'
      using errcode = '23505';
  end if;

  if length(btrim(coalesce(p_name, ''))) = 0 then
    raise exception 'Le nom de l’organisation est obligatoire'
      using errcode = '22023';
  end if;

  if length(btrim(coalesce(p_farm_name, ''))) = 0 then
    raise exception 'Le nom de la ferme est obligatoire'
      using errcode = '22023';
  end if;

  select * into v_plan from public.plans where code = 'standard';
  if not found then
    raise exception 'Plan inconnu : %', 'standard' using errcode = '22023';
  end if;

  v_slug := nullif(regexp_replace(
    regexp_replace(lower(btrim(p_name)), '[^a-z0-9]+', '-', 'g'),
    '(^-+|-+$)', '', 'g'
  ), '');
  v_slug := coalesce(left(v_slug, 50), 'ferme');
  if exists (select 1 from public.organizations o where o.slug = v_slug) then
    v_slug := v_slug || '-' || substr(gen_random_uuid()::text, 1, 6);
  end if;

  insert into public.organizations (name, slug, created_by, creation_operation_id)
  values (btrim(p_name), v_slug, v_user, p_operation_id)
  returning id into v_org;

  insert into public.farms (organization_id, name, created_by)
  values (v_org, btrim(p_farm_name), v_user)
  returning id into v_farm;

  -- L'eleveur qui s'inscrit fait tout lui-meme jusqu'a preuve du
  -- contraire : sans precision, il recoit les quatre blocs (ADR-027).
  insert into public.organization_members (
    organization_id, user_id, role, status, joined_at, created_by, duties
  ) values (
    v_org, v_user, 'farm_manager', 'active', now(), v_user,
    coalesce(p_duties, enum_range(null::public.member_duty))
  );

  -- L'ESSAI EST UN ABONNEMENT, pas une absence d'abonnement. Une
  -- organisation sans ligne ne se bloque jamais ; celle-ci passe en
  -- lecture seule a l'echeance, par `app.organization_write_locked`.
  v_end := now() + make_interval(days => v_plan.trial_days);

  insert into public.subscriptions (
    organization_id, plan_id, status, current_period_start,
    current_period_end, trial_ends_at, provider
  ) values (
    v_org, v_plan.id, 'trialing', now(), v_end, v_end, 'manual'
  )
  returning id into v_sub;

  insert into public.subscription_events (
    organization_id, subscription_id, event_type, provider, payload
  ) values (
    v_org, v_sub, 'trial_started', 'manual',
    jsonb_build_object('plan', v_plan.code, 'trial_ends_at', v_end)
  );

  return jsonb_build_object(
    'organization_id', v_org,
    'organization_name', btrim(p_name),
    'farm_id', v_farm,
    'trial_ends_at', v_end,
    'created', true
  );
end;
$function$;

-- app.enforce_not_in_future()
CREATE OR REPLACE FUNCTION app.enforce_not_in_future()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_day date := (to_jsonb(new) ->> tg_argv[0])::date;
begin
  -- UNE CORRECTION QUI NE TOUCHE PAS LA DATE RESTE POSSIBLE. Elle l'etait
  -- deja sous la fenetre, et pour la meme raison : sans cela, une ligne
  -- deja fautive deviendrait immodifiable.
  if tg_op = 'UPDATE'
     and v_day is not distinct from (to_jsonb(old) ->> tg_argv[0])::date then
    return new;
  end if;

  if v_day > current_date then
    raise exception
      'Date future : le % n’a pas encore eu lieu',
      to_char(v_day, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;

  return new;
end;
$function$;

-- app.guard_attachment_delete()
CREATE OR REPLACE FUNCTION app.guard_attachment_delete()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_farm uuid;
  v_day  date;
begin
  if (select auth.uid()) is null or app.is_platform_admin() then
    return old;
  end if;

  if app.organization_write_locked(old.organization_id) then
    raise exception
      'Abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  if old.expense_id is not null then
    select e.farm_id, e.incurred_on into v_farm, v_day
      from public.expenses e
     where e.id = old.expense_id;

    perform app.assert_period_open(v_farm, v_day);
  end if;

  return old;
end;
$function$;

-- app.guard_attachment_insert()
CREATE OR REPLACE FUNCTION app.guard_attachment_insert()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_count integer;
begin
  if (select auth.uid()) is null or app.is_platform_admin() then
    return new;
  end if;

  if app.organization_write_locked(new.organization_id) then
    raise exception
      'Abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  if new.expense_id is not null then
    -- Le verrou sérialise deux ajouts simultanés sur la même dépense.
    perform 1 from public.expenses e where e.id = new.expense_id for update;

    select count(*) into v_count
      from public.attachments a
     where a.expense_id = new.expense_id;

    if v_count >= 5 then
      raise exception
        'Cinq justificatifs au plus par dépense : retirez-en un avant d’en joindre un autre'
        using errcode = '23514';
    end if;
  end if;

  return new;
end;
$function$;

-- app.guard_contact_archive()
CREATE OR REPLACE FUNCTION app.guard_contact_archive()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if new.archived_at is distinct from old.archived_at
     and (select auth.uid()) is not null
     and not app.has_org_role(
       new.organization_id, array['farm_manager']::public.org_role[]) then
    raise exception 'Seul le responsable archive une fiche'
      using errcode = '42501';
  end if;
  new.updated_by := coalesce((select auth.uid()), new.updated_by);
  return new;
end;
$function$;

-- app.guard_deletion_request()
CREATE OR REPLACE FUNCTION app.guard_deletion_request()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if (new.deletion_requested_at is distinct from old.deletion_requested_at
      or new.deletion_requested_by is distinct from old.deletion_requested_by)
     and coalesce(current_setting('wousson.deletion_request', true), '') <> 'on'
  then
    raise exception 'La demande de suppression ne se pose ni ne se retire à la main'
      using errcode = '42501';
  end if;
  return new;
end;
$function$;

-- app.guard_entry_delete()
CREATE OR REPLACE FUNCTION app.guard_entry_delete()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_old jsonb := to_jsonb(old);
begin
  if (select auth.uid()) is null or app.is_platform_admin() then
    return old;
  end if;

  if app.organization_write_locked(old.organization_id) then
    raise exception
      'Abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  perform app.assert_period_open(
    (v_old ->> 'farm_id')::uuid,
    (v_old ->> tg_argv[0])::date
  );

  return old;
end;
$function$;

-- app.guard_feed_purchase_columns()
CREATE OR REPLACE FUNCTION app.guard_feed_purchase_columns()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  v_suivi text[] := array['contact_id', 'updated_at', 'updated_by', 'version'];
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.purchase_item_id is not null or new.inventory_movement_id is not null then
      raise exception 'Un achat d’aliment s’enregistre par la feuille Dépense'
        using errcode = '42501';
    end if;
    return new;
  end if;

  if old.inventory_movement_id is not null then
    if (to_jsonb(new) - v_suivi) = (to_jsonb(old) - v_suivi) then
      return new;
    end if;
    raise exception 'Cette dépense a fait entrer de l’aliment en stock : la corriger ou l’annuler depuis sa feuille'
      using errcode = '42501';
  end if;

  -- Une ancienne depense ne devient pas un achat parce qu'on la reprend.
  if new.purchase_item_id is not null or new.inventory_movement_id is not null then
    raise exception 'Une dépense existante ne devient pas un achat d’aliment'
      using errcode = '42501';
  end if;

  return new;
end;
$function$;

-- app.guard_invitation_not_platform_admin()
CREATE OR REPLACE FUNCTION app.guard_invitation_not_platform_admin()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if exists (
    select 1
    from app.platform_admins pa
    join auth.users u on u.id = pa.user_id
    where lower(btrim(u.email)) = new.email
  ) then
    -- MESSAGE VOLONTAIREMENT NEUTRE. Dire « c'est un administrateur
    -- plateforme » donnerait un oracle : il suffirait d'inviter une
    -- adresse pour savoir si elle en est un.
    raise exception 'Cette adresse ne peut pas être invitée'
      using errcode = '42501';
  end if;

  return new;
end;
$function$;

-- app.guard_invitation_scope()
CREATE OR REPLACE FUNCTION app.guard_invitation_scope()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.role = 'farm_operator' and new.farm_id is null then
    raise exception
      'Un gestionnaire doit être rattaché à une ferme'
      using errcode = 'check_violation',
            hint = 'Choisissez la ferme de rattachement avant d''inviter.';
  end if;

  if new.role = 'farm_manager' and new.farm_id is not null then
    raise exception
      'Un responsable couvre toute l’organisation, pas une ferme'
      using errcode = 'check_violation',
            hint = 'Laissez la ferme vide pour un responsable.';
  end if;

  return new;
end;
$function$;

-- app.guard_last_active_manager()
CREATE OR REPLACE FUNCTION app.guard_last_active_manager()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not exists (
    select 1
    from public.organization_members om
    where om.organization_id = new.organization_id
      and om.role = 'farm_manager'
      and om.status = 'active'
  ) then
    raise exception
      'Cette organisation doit conserver au moins un responsable actif'
      using errcode = '23514',
            hint = 'promouvoir un autre membre responsable avant de retirer celui-ci';
  end if;

  return null;
end;
$function$;

-- app.guard_member_duties()
CREATE OR REPLACE FUNCTION app.guard_member_duties()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select auth.uid());
begin
  if new.duties is distinct from old.duties
     and v_actor is not null
     and not app.has_org_role(
       new.organization_id, array['farm_manager']::public.org_role[]
     ) then
    raise exception 'Seul un responsable attribue les blocs de gestes'
      using errcode = '42501';
  end if;

  return new;
end;
$function$;

-- app.guard_member_self_demotion()
CREATE OR REPLACE FUNCTION app.guard_member_self_demotion()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select auth.uid());
begin
  -- Aucun acteur identifie : migration, tache de maintenance ou outil
  -- serveur. Ces chemins sont deja traçables par ailleurs.
  if v_actor is null or new.user_id <> v_actor then
    return new;
  end if;

  if new.role is distinct from old.role then
    raise exception
      'Vous ne pouvez pas modifier votre propre rôle'
      using errcode = '42501',
            hint = 'un autre responsable de l''organisation doit le faire';
  end if;

  if old.status = 'active' and new.status <> 'active' then
    raise exception
      'Vous ne pouvez pas retirer votre propre accès'
      using errcode = '42501',
            hint = 'un autre responsable de l''organisation doit le faire';
  end if;

  return new;
end;
$function$;

-- app.guard_membership_not_platform_admin()
CREATE OR REPLACE FUNCTION app.guard_membership_not_platform_admin()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if exists (select 1 from app.platform_admins pa where pa.user_id = new.user_id) then
    raise exception
      'Un compte de l’équipe Wousson n’appartient à aucune organisation'
      using errcode = '42501';
  end if;

  return new;
end;
$function$;

-- app.guard_retired_role()
CREATE OR REPLACE FUNCTION app.guard_retired_role()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
begin
  if new.role = 'field_agent' then
    raise exception
      'Le rôle agent terrain n’existe plus'
      using errcode = '22023',
            hint = 'Le gestionnaire de ferme a repris ses attributions.';
  end if;

  return new;
end;
$function$;

-- app.lock_arrival(p_event_id uuid)
CREATE OR REPLACE FUNCTION app.lock_arrival(p_event_id uuid)
 RETURNS livestock_events
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_event public.livestock_events%rowtype;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  select * into v_event
  from public.livestock_events e
  where e.id = p_event_id
  for update;

  if not found
     or not (v_event.farm_id = any (app.current_user_farm_ids())) then
    raise exception 'Arrivage introuvable' using errcode = 'P0002';
  end if;

  if not (
    app.has_org_role(v_event.organization_id, array['farm_manager']::public.org_role[])
    or app.has_duty(v_event.organization_id, 'collection')
  ) then
    raise exception 'Ce geste n’appartient pas à votre rôle' using errcode = '42501';
  end if;

  if v_event.event_type <> 'arrival' then
    raise exception 'Seul un arrivage se modifie ou s’annule' using errcode = '22023';
  end if;

  return v_event;
end;
$function$;

-- app.new_payment_reference()
CREATE OR REPLACE FUNCTION app.new_payment_reference()
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_alphabet constant text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  v_candidat text;
begin
  for _ in 1..20 loop
    v_candidat := 'WSN-';
    for _ in 1..6 loop
      v_candidat := v_candidat ||
        substr(v_alphabet, 1 + floor(random() * length(v_alphabet))::int, 1);
    end loop;

    if not exists (
      select 1 from public.subscription_payments where reference = v_candidat
    ) then
      return v_candidat;
    end if;
  end loop;

  -- Vingt echecs d'affilee signifient que l'espace est sature, pas qu'on a
  -- eu de la malchance. Echouer bruyamment vaut mieux que boucler.
  raise exception 'Impossible de tirer une référence de paiement libre'
    using errcode = '53400';
end;
$function$;

-- app.require_active_subscription()
CREATE OR REPLACE FUNCTION app.require_active_subscription()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org uuid := coalesce(new.organization_id, old.organization_id);
begin
  -- PAS DE CONTOURNEMENT POUR LA PLATEFORME (ADR-004).
  if app.organization_write_locked(v_org) then
    raise exception
      'Abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  return new;
end;
$function$;

-- app.require_farm_duty(p_farm_id uuid, p_duty member_duty)
CREATE OR REPLACE FUNCTION app.require_farm_duty(p_farm_id uuid, p_duty member_duty)
 RETURNS uuid
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org uuid;
begin
  if (select auth.uid()) is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  select f.organization_id into v_org
  from public.farms f
  where f.id = p_farm_id;

  if v_org is null or not (p_farm_id = any (app.current_user_farm_ids())) then
    raise exception 'Ferme hors de votre périmètre' using errcode = '42501';
  end if;

  if not app.has_duty(v_org, p_duty) then
    raise exception 'Ce geste n’appartient pas à votre rôle' using errcode = '42501';
  end if;

  return v_org;
end;
$function$;

-- public.accept_invitation(p_token text)
CREATE OR REPLACE FUNCTION public.accept_invitation(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_email text;
  v_confirmed timestamptz;
  v_invitation record;
  v_organization_name text;
  v_other_org uuid;
begin
  if v_user_id is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  select u.email, u.email_confirmed_at
  into v_email, v_confirmed
  from auth.users u
  where u.id = v_user_id;

  -- Meme code que « ce n'est pas votre invitation » : les deux refus
  -- doivent se ressembler vus de l'exterieur.
  if v_confirmed is null then
    raise exception 'L’adresse de ce compte n’est pas confirmée'
      using errcode = '42501';
  end if;

  select * into v_invitation
  from public.invitations i
  where i.token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex')
  for update;

  if v_invitation.id is null then
    raise exception 'Invitation introuvable' using errcode = '42501';
  end if;

  -- Le jeton designe une adresse. Il ne vaut pas pour une autre.
  --
  -- VERIFIE AVANT L'ETAT, et l'ordre compte : dire « deja acceptee » a
  -- qui n'est pas le destinataire lui apprendrait qu'un jeton en main est
  -- un vrai jeton.
  if lower(btrim(v_email)) <> v_invitation.email then
    raise exception 'Cette invitation ne concerne pas ce compte'
      using errcode = '42501';
  end if;

  -- L'ECRITURE QUI ETAIT ICI NE SURVIVAIT PAS. La fonction marquait
  -- l'invitation `expired`, puis levait -- et la levee annulait le
  -- `update` qui la precedait, PostgreSQL n'ayant pas de transaction
  -- autonome. Le statut restait donc `pending` a jamais : la liste du
  -- responsable montrait « En attente » pour une invitation morte, et la
  -- purge, qui ne cherche que `revoked` et `expired`, ne l'emportait
  -- jamais. C'est `purge_closed_invitations` qui traite le cas, plus bas.
  if v_invitation.status = 'expired'
     or (v_invitation.status = 'pending' and v_invitation.expires_at <= now())
  then
    raise exception 'Invitation expirée' using errcode = '22023';
  end if;

  -- Acceptee ou revoquee : l'invitation a deja servi, ou on la lui a
  -- retiree. `55000` -- l'objet n'est pas dans l'etat requis -- separe ce
  -- cas de l'expiration, qui appelle une autre conduite.
  if v_invitation.status <> 'pending' then
    raise exception 'Invitation déjà %', v_invitation.status
      using errcode = '55000';
  end if;

  -- Une organisation par compte : accepter ailleurs ne se verrait pas.
  select om.organization_id into v_other_org
  from public.organization_members om
  where om.user_id = v_user_id
    and om.status = 'active'
    and om.organization_id <> v_invitation.organization_id
  limit 1;

  if v_other_org is not null then
    raise exception 'Ce compte appartient déjà à une autre organisation'
      using errcode = '23505',
            hint = 'Faites-vous retirer de votre organisation actuelle, '
                   'ou utilisez une autre adresse.';
  end if;

  insert into public.organization_members (
    organization_id, user_id, role, status, joined_at, created_by, duties
  ) values (
    v_invitation.organization_id, v_user_id, v_invitation.role,
    'active', now(), v_invitation.created_by, v_invitation.duties
  )
  on conflict (organization_id, user_id) do update
    set status = 'active', joined_at = now();

  if v_invitation.farm_id is not null then
    insert into public.farm_members (
      organization_id, farm_id, user_id, created_by
    ) values (
      v_invitation.organization_id, v_invitation.farm_id, v_user_id,
      v_invitation.created_by
    )
    on conflict (farm_id, user_id) do nothing;
  end if;

  update public.invitations
  set status = 'accepted',
      accepted_at = now(),
      accepted_by = v_user_id,
      updated_at = now()
  where id = v_invitation.id;

  select o.name into v_organization_name
  from public.organizations o
  where o.id = v_invitation.organization_id;

  return jsonb_build_object(
    'organization_id', v_invitation.organization_id,
    'organization_name', v_organization_name,
    'role', v_invitation.role,
    'duties', to_jsonb(v_invitation.duties),
    'farm_id', v_invitation.farm_id
  );
end;
$function$;

-- public.accept_legal_documents()
CREATE OR REPLACE FUNCTION public.accept_legal_documents()
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  insert into public.legal_acceptances (user_id, code, version)
  select v_user, v.code, v.version
  from app.current_legal_versions() v
  on conflict (user_id, code, version) do nothing;

  return true;
end;
$function$;

-- public.attach_provider_checkout(p_reference text, p_provider_payment_id text, p_checkout_url text)
CREATE OR REPLACE FUNCTION public.attach_provider_checkout(p_reference text, p_provider_payment_id text, p_checkout_url text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_paiement public.subscription_payments%rowtype;
begin
  update public.subscription_payments
  set provider_payment_id = coalesce(p_provider_payment_id, provider_payment_id),
      checkout_url        = coalesce(p_checkout_url, checkout_url),
      updated_at          = now()
  where reference = p_reference
    and status in ('pending', 'processing')
  returning * into v_paiement;

  if not found then
    raise exception 'Référence inconnue ou déjà réglée' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'reference',    v_paiement.reference,
    'checkout_url', v_paiement.checkout_url
  );
end;
$function$;

-- public.attach_sales_by_name(p_contact_id uuid, p_name text)
CREATE OR REPLACE FUNCTION public.attach_sales_by_name(p_contact_id uuid, p_name text)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org   uuid;
  v_count integer;
begin
  select c.organization_id into v_org
  from public.contacts c where c.id = p_contact_id;

  if v_org is null or not app.has_duty(v_org, 'sales') then
    raise exception 'Ce geste n’appartient pas à votre rôle' using errcode = '42501';
  end if;

  update public.sales s
     set contact_id = p_contact_id,
         updated_by = (select auth.uid())
   where s.organization_id = v_org
     and s.contact_id is null
     and app.has_farm_access(s.farm_id)
     and lower(regexp_replace(btrim(s.customer_name), '\s+', ' ', 'g'))
       = lower(regexp_replace(btrim(p_name), '\s+', ' ', 'g'));

  get diagnostics v_count = row_count;
  return v_count;
end;
$function$;

-- public.billing_portal_target(p_organization_id uuid)
CREATE OR REPLACE FUNCTION public.billing_portal_target(p_organization_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org uuid;
  v_sub public.subscriptions%rowtype;
begin
  v_org := coalesce(p_organization_id, (
    select om.organization_id
    from public.organization_members om
    where om.user_id = (select auth.uid())
      and om.status = 'active'
      and om.role = 'farm_manager'
    limit 1
  ));

  if v_org is null
     or not app.has_org_role(v_org, array['farm_manager']::public.org_role[])
  then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_sub
  from public.subscriptions
  where organization_id = v_org;

  if v_sub.provider_customer_id is null then
    raise exception 'Aucun abonnement en ligne à gérer.' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'provider',    v_sub.provider,
    'customer_id', v_sub.provider_customer_id
  );
end;
$function$;

-- public.cancel_livestock_arrival(p_event_id uuid)
CREATE OR REPLACE FUNCTION public.cancel_livestock_arrival(p_event_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_event public.livestock_events%rowtype := app.lock_arrival(p_event_id);
begin
  if v_event.is_initial then
    raise exception 'La mise en place ne s’annule pas : corrigez-la'
      using errcode = '22023';
  end if;

  -- Rejoue : deja fait.
  if v_event.cancelled_at is not null then
    return;
  end if;

  update public.livestock_events
     set cancelled_at = now(),
         cancelled_by = (select auth.uid())
   where id = v_event.id;

  perform app.assert_population_not_negative(
    v_event.farm_id, v_event.category, v_event.occurred_on);
end;
$function$;

-- public.cancel_organization_deletion()
CREATE OR REPLACE FUNCTION public.cancel_organization_deletion()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_row  public.organizations%rowtype;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_row
  from public.organizations o
  where o.id = v_org
  for update;

  if v_row.deletion_requested_at is not null then
    perform set_config('wousson.deletion_request', 'on', true);
    update public.organizations o
       set deletion_requested_at = null,
           deletion_requested_by = null
     where o.id = v_org
    returning * into v_row;
    perform set_config('wousson.deletion_request', 'off', true);
  end if;

  return app.deletion_status(v_row);
end;
$function$;

-- public.cancel_subscription_checkout(p_reference text)
CREATE OR REPLACE FUNCTION public.cancel_subscription_checkout(p_reference text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_paiement public.subscription_payments%rowtype;
begin
  select * into v_paiement
  from public.subscription_payments
  where reference = p_reference
  for update;

  if not found then
    raise exception 'Référence inconnue' using errcode = '22023';
  end if;

  if not app.has_org_role(
       v_paiement.organization_id,
       array['farm_manager']::public.org_role[]
     ) then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  if v_paiement.status <> 'pending' then
    raise exception 'Ce règlement n’est plus annulable' using errcode = '22023';
  end if;

  -- Une transaction existe chez le fournisseur : le client peut l'avoir
  -- payée sans que le webhook soit arrivé. Seul le fournisseur l'annule.
  if v_paiement.provider_payment_id is not null then
    raise exception
      'Ce paiement est ouvert chez le fournisseur : il ne peut pas être abandonné ici, reprenez-le ou laissez-le expirer'
      using errcode = '22023';
  end if;

  update public.subscription_payments
  set status = 'cancelled', updated_at = now()
  where id = v_paiement.id;

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     amount, currency, payload)
  values
    (v_paiement.organization_id, v_paiement.subscription_id, v_paiement.id,
     'payment_cancelled', v_paiement.provider, v_paiement.amount,
     v_paiement.currency,
     jsonb_build_object('reference', v_paiement.reference, 'by', 'client'));

  return jsonb_build_object(
    'reference', v_paiement.reference,
    'status',    'cancelled'
  );
end;
$function$;

-- public.close_account(p_user_id uuid)
CREATE OR REPLACE FUNCTION public.close_account(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_member public.organization_members%rowtype;
  v_managers integer;
  v_name text;
  v_avatar text;
begin
  if exists (select 1 from app.platform_admins pa where pa.user_id = p_user_id) then
    raise exception 'Un compte de l’équipe ne se ferme pas depuis l’application'
      using errcode = '42501';
  end if;

  for v_member in
    select * from public.organization_members om
     where om.user_id = p_user_id
     order by om.created_at
  loop
    -- Deux responsables qui partent en meme temps : le second attend ici,
    -- puis compte un seul responsable et se voit refuse.
    perform 1 from public.organizations o
     where o.id = v_member.organization_id
       for update;

    if v_member.role = 'farm_manager' and v_member.status = 'active' then
      select count(*) into v_managers
      from public.organization_members om
      where om.organization_id = v_member.organization_id
        and om.role = 'farm_manager'
        and om.status = 'active';

      if v_managers <= 1 then
        raise exception
          'Dernier responsable actif : demandez la suppression de l’organisation, ou nommez d’abord un autre responsable'
          using errcode = '22023';
      end if;
    end if;

    select p.full_name into v_name from public.profiles p where p.id = p_user_id;

    insert into public.audit_log (
      actor_user_id, organization_id, action, entity_type, entity_id,
      before_data
    )
    values (
      p_user_id, v_member.organization_id, 'delete', 'organization_member',
      p_user_id,
      to_jsonb(v_member)
        || jsonb_build_object('full_name', v_name, 'account_closed', true)
    );

    delete from public.farm_members fm
     where fm.user_id = p_user_id
       and fm.organization_id = v_member.organization_id;

    delete from public.organization_members om
     where om.user_id = p_user_id
       and om.organization_id = v_member.organization_id;
  end loop;

  select p.avatar_path into v_avatar from public.profiles p where p.id = p_user_id;

  update public.profiles p
     set phone = null,
         avatar_path = null,
         email = null
   where p.id = p_user_id;

  -- Le chemin de la photo repart : c'est la fonction Edge qui efface
  -- l'objet, PostgreSQL ne le peut pas.
  return jsonb_build_object('user_id', p_user_id, 'avatar_path', v_avatar);
end;
$function$;

-- public.close_period(p_farm_id uuid, p_month date, p_note text)
CREATE OR REPLACE FUNCTION public.close_period(p_farm_id uuid, p_month date, p_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_month    date := date_trunc('month', p_month)::date;
  v_existing public.period_closures%rowtype;
  v_row      public.period_closures%rowtype;
  v_ouvert   date;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  select f.organization_id into v_org
  from public.farms f
  where f.id = p_farm_id;

  -- Meme message qu'un refus de droit : dire « cette ferme n'existe pas »
  -- a qui n'y a pas acces revient a confirmer qu'elle existe ailleurs.
  if v_org is null
     or not app.has_farm_access(p_farm_id)
     or not app.has_org_role(
              v_org, array['farm_manager']::public.org_role[]) then
    raise exception 'Réservé au responsable de cette ferme'
      using errcode = '42501';
  end if;

  -- LE MOIS DOIT ETRE REVOLU. Sans cette garde, un responsable qui
  -- cloture le 2 septembre tue son mois en cours -- et comme il n'y a pas
  -- de reouverture, il le tue pour de bon.
  if v_month >= date_trunc('month', current_date)::date then
    raise exception
      'Le mois % n’est pas révolu : il se clôture à partir du %',
      to_char(v_month, 'MM/YYYY'),
      to_char((v_month + interval '1 month')::date, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;

  select pc.* into v_existing
  from public.period_closures pc
  where pc.farm_id = p_farm_id
    and pc.period_month = v_month;

  -- IDEMPOTENT. Deux appareils qui cloturent le meme mois obtiennent la
  -- meme reponse, et la seconde n'est pas une erreur.
  if found then
    return jsonb_build_object(
      'period_month', v_existing.period_month,
      'closed_at', v_existing.closed_at,
      'closed_by', v_existing.closed_by,
      'already_closed', true
    );
  end if;

  -- DANS L'ORDRE. Clore septembre en laissant aout ouvert produirait un
  -- verrou en gruyere : le bilan de septembre serait arrete pendant qu'un
  -- mois plus ancien continue de bouger.
  select min(t.mois) into v_ouvert
  from (
    select date_trunc('month', c.collection_date)::date as mois
      from public.egg_collections c where c.farm_id = p_farm_id
    union all
    select date_trunc('month', e.occurred_on)::date
      from public.livestock_events e where e.farm_id = p_farm_id
    union all
    select date_trunc('month', m.occurred_on)::date
      from public.inventory_movements m where m.farm_id = p_farm_id
    union all
    select date_trunc('month', x.incurred_on)::date
      from public.expenses x where x.farm_id = p_farm_id
    union all
    select date_trunc('month', v.occurred_on)::date
      from public.sales v where v.farm_id = p_farm_id
    union all
    select date_trunc('month', pa.paid_on)::date
      from public.payments pa
      join public.sales v2 on v2.id = pa.sale_id
     where v2.farm_id = p_farm_id
  ) t
  where t.mois < v_month
    and not exists (
      select 1
      from public.period_closures pc
      where pc.farm_id = p_farm_id
        and pc.period_month = t.mois
    );

  if v_ouvert is not null then
    raise exception
      'Clôturez d’abord % : un mois antérieur porte des données et reste '
      'ouvert',
      to_char(v_ouvert, 'MM/YYYY')
      using errcode = '22023';
  end if;

  insert into public.period_closures
    (organization_id, farm_id, period_month, closed_by, note)
  values
    (v_org, p_farm_id, v_month, v_user, nullif(btrim(p_note), ''))
  returning * into v_row;

  return jsonb_build_object(
    'period_month', v_row.period_month,
    'closed_at', v_row.closed_at,
    'closed_by', v_row.closed_by,
    'already_closed', false
  );

exception
  -- Deux appareils exactement simultanes : le second perd la course a
  -- l'insertion, pas la reponse.
  when unique_violation then
    select pc.* into v_existing
    from public.period_closures pc
    where pc.farm_id = p_farm_id
      and pc.period_month = v_month;

    return jsonb_build_object(
      'period_month', v_existing.period_month,
      'closed_at', v_existing.closed_at,
      'closed_by', v_existing.closed_by,
      'already_closed', true
    );
end;
$function$;

-- public.close_support_conversation(p_id uuid)
CREATE OR REPLACE FUNCTION public.close_support_conversation(p_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not (select app.is_platform_admin()) then
    raise exception 'Réservé à l’équipe Wousson' using errcode = '42501';
  end if;

  update public.support_conversations
     set status = 'clos', updated_at = now()
   where id = p_id;

  if not found then
    raise exception 'Conversation introuvable' using errcode = 'P0002';
  end if;
end;
$function$;

-- public.correct_livestock_arrival(p_event_id uuid, p_quantity integer, p_occurred_on date, p_hatch_date date, p_notes text)
CREATE OR REPLACE FUNCTION public.correct_livestock_arrival(p_event_id uuid, p_quantity integer, p_occurred_on date, p_hatch_date date, p_notes text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_event public.livestock_events%rowtype := app.lock_arrival(p_event_id);
  v_from  date := least(v_event.occurred_on, p_occurred_on);
  v_floor integer;
begin
  if v_event.cancelled_at is not null then
    raise exception 'Cet arrivage est annulé' using errcode = '22023';
  end if;

  select l.low_count into v_floor
  from app.population_low_point(v_event.farm_id, v_event.category, v_from) l;

  update public.livestock_events
     set quantity    = p_quantity,
         occurred_on = p_occurred_on,
         hatch_date  = p_hatch_date,
         notes       = nullif(btrim(p_notes), '')
   where id = v_event.id;

  perform app.assert_population_not_negative(
    v_event.farm_id, v_event.category, v_from, v_floor);
end;
$function$;

-- public.create_farm(p_organization_id uuid, p_name text, p_operation_id uuid, p_location text)
CREATE OR REPLACE FUNCTION public.create_farm(p_organization_id uuid, p_name text, p_operation_id uuid, p_location text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user     uuid := (select auth.uid());
  v_existing public.farms%rowtype;
  v_farm     uuid;
  v_name     text := btrim(coalesce(p_name, ''));
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  if not (
    app.has_org_role(p_organization_id, array['farm_manager'::public.org_role])
    or app.is_platform_admin()
  ) then
    raise exception 'Seul le responsable ouvre une ferme' using errcode = '42501';
  end if;

  if p_operation_id is null then
    raise exception 'Identifiant d’opération manquant' using errcode = '22023';
  end if;

  select * into v_existing
  from public.farms f
  where f.creation_operation_id = p_operation_id
    and f.organization_id = p_organization_id;

  if found then
    return jsonb_build_object('farm_id', v_existing.id,
                              'farm_name', v_existing.name,
                              'created', false);
  end if;

  if app.organization_write_locked(p_organization_id) then
    raise exception 'Abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  if length(v_name) not between 1 and 120 then
    raise exception 'Le nom de la ferme est obligatoire' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.farms f
     where f.organization_id = p_organization_id
       and lower(f.name) = lower(v_name)
  ) then
    raise exception 'Une ferme porte déjà ce nom dans votre organisation'
      using errcode = '23505';
  end if;

  insert into public.farms (
    organization_id, name, location, timezone, created_by, creation_operation_id
  )
  select p_organization_id, v_name, nullif(btrim(p_location), ''),
         o.timezone, v_user, p_operation_id
  from public.organizations o
  where o.id = p_organization_id
  returning id into v_farm;

  return jsonb_build_object('farm_id', v_farm, 'farm_name', v_name,
                            'created', true);
end;
$function$;

-- public.create_invitation(p_email text, p_role org_role, p_farm_id uuid, p_valid_for interval, p_organization_id uuid, p_duties member_duty[])
CREATE OR REPLACE FUNCTION public.create_invitation(p_email text, p_role org_role, p_farm_id uuid DEFAULT NULL::uuid, p_valid_for interval DEFAULT '7 days'::interval, p_organization_id uuid DEFAULT NULL::uuid, p_duties member_duty[] DEFAULT NULL::member_duty[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_is_platform boolean;
  v_organization_id uuid;
  v_email text := lower(btrim(p_email));
  v_token text;
  v_invitation_id uuid;
  -- Sans precision, un gestionnaire recoit les quatre blocs et un
  -- responsable aucun : exactement ce que faisait chaque role avant
  -- l'ADR-027.
  v_duties public.member_duty[] := coalesce(
    p_duties,
    case when p_role = 'farm_operator'
      then enum_range(null::public.member_duty)
      else array[]::public.member_duty[]
    end
  );
begin
  if v_user_id is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  if position('@' in v_email) < 2 then
    raise exception 'Adresse invalide' using errcode = '22023';
  end if;

  v_is_platform := app.is_platform_admin();

  if v_is_platform and p_organization_id is not null then
    -- L'equipe plateforme designe l'organisation cible.
    if not exists (
      select 1 from public.organizations o where o.id = p_organization_id
    ) then
      raise exception 'Organisation inconnue' using errcode = '23503';
    end if;
    v_organization_id := p_organization_id;
  else
    -- Tout le monde d'autre invite dans SA propre organisation, quel que
    -- soit le parametre transmis.
    select om.organization_id into v_organization_id
    from public.organization_members om
    where om.user_id = v_user_id and om.status = 'active'
    limit 1;

    if v_organization_id is null then
      raise exception 'Aucune organisation active' using errcode = '42501';
    end if;

    if not app.has_org_role(
         v_organization_id, array['farm_manager']::public.org_role[]
       ) then
      raise exception 'Droit insuffisant pour inviter'
        using errcode = '42501';
    end if;
  end if;

  if p_farm_id is not null
     and not exists (
       select 1 from public.farms f
       where f.id = p_farm_id and f.organization_id = v_organization_id
     ) then
    raise exception 'Ferme inconnue dans cette organisation'
      using errcode = '23503';
  end if;

  if exists (
    select 1 from public.organization_members om
    join public.profiles p on p.id = om.user_id
    where om.organization_id = v_organization_id and p.email = v_email
  ) then
    raise exception 'Cette adresse est déjà membre de l’organisation'
      using errcode = '23505';
  end if;

  v_token := encode(extensions.gen_random_bytes(32), 'hex');

  update public.invitations
  set status = 'revoked', updated_at = now()
  where organization_id = v_organization_id
    and email = v_email
    and status = 'pending';

  insert into public.invitations (
    organization_id, email, role, farm_id, token_hash, expires_at,
    created_by, duties
  ) values (
    v_organization_id, v_email, p_role, p_farm_id,
    encode(extensions.digest(v_token, 'sha256'), 'hex'),
    now() + p_valid_for,
    v_user_id, v_duties
  )
  returning id into v_invitation_id;

  return jsonb_build_object(
    'invitation_id', v_invitation_id,
    'organization_id', v_organization_id,
    'email', v_email,
    'role', p_role,
    'duties', to_jsonb(v_duties),
    'expires_at', now() + p_valid_for,
    'token', v_token
  );
end;
$function$;

-- public.create_own_organization(p_name text, p_farm_name text, p_operation_id uuid, p_duties member_duty[], p_full_name text)
CREATE OR REPLACE FUNCTION public.create_own_organization(p_name text, p_farm_name text, p_operation_id uuid, p_duties member_duty[] DEFAULT NULL::member_duty[], p_full_name text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  -- Absent : l'application d'avant ce changement. Le profil reste tel quel.
  if p_full_name is not null then
    if length(btrim(p_full_name)) not between 1 and 200 then
      raise exception 'Votre nom est obligatoire' using errcode = '22023';
    end if;

    update public.profiles p
       set full_name = btrim(p_full_name)
     where p.id = v_user
       and p.full_name is distinct from btrim(p_full_name);
  end if;

  return app.create_own_organization_core(
    p_name, p_farm_name, p_operation_id, p_duties);
end;
$function$;

-- public.create_whatsapp_link_code()
CREATE OR REPLACE FUNCTION public.create_whatsapp_link_code()
 RETURNS TABLE(code text, expires_at timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_code     text;
  v_expires  timestamptz := now() + interval '15 minutes';
begin
  select m.organization_id into v_org
  from public.organization_members m
  where m.user_id = v_user and m.status = 'active'
  limit 1;

  if v_user is null or v_org is null then
    raise exception 'Seul un membre actif relie un numéro WhatsApp'
      using errcode = '42501';
  end if;

  -- Un seul code vivant par membre : le précédent ne sert plus.
  delete from public.whatsapp_link_codes c where c.user_id = v_user;

  loop
    select string_agg(
             substr(v_alphabet, 1 + (get_byte(extensions.gen_random_bytes(1), 0) % 32), 1),
             '')
      into v_code
    from generate_series(1, 8);
    exit when not exists (select 1 from public.whatsapp_link_codes c where c.code = v_code);
  end loop;

  insert into public.whatsapp_link_codes (code, organization_id, user_id, expires_at)
  values (v_code, v_org, v_user, v_expires);

  return query select v_code, v_expires;
end;
$function$;

-- public.delete_farm(p_farm_id uuid, p_confirm_name text)
CREATE OR REPLACE FUNCTION public.delete_farm(p_farm_id uuid, p_confirm_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_farm public.farms%rowtype;
begin
  if not app.is_platform_admin() then
    raise exception 'Réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  select * into v_farm from public.farms where id = p_farm_id;

  if not found then
    raise exception 'Ferme introuvable' using errcode = '22023';
  end if;

  if btrim(coalesce(p_confirm_name, '')) is distinct from btrim(v_farm.name) then
    raise exception
      'Le nom saisi ne correspond pas à la ferme' using errcode = '22023';
  end if;

  -- LA TRACE D'ABORD. Ecrite tant que la ferme existe encore, et
  -- conservee ensuite : `farm_id` ne porte aucune cle etrangere.
  insert into public.audit_log (
    actor_user_id, is_platform_actor, organization_id, farm_id,
    action, entity_type, entity_id, before_data
  )
  values (
    (select auth.uid()), true, v_farm.organization_id, v_farm.id,
    'delete', 'farm', v_farm.id, to_jsonb(v_farm)
  );

  perform app.purge_farm_contents(p_farm_id);
  delete from public.farms where id = p_farm_id;

  return jsonb_build_object(
    'farm_id', v_farm.id,
    'farm_name', v_farm.name,
    'organization_id', v_farm.organization_id
  );
end;
$function$;

-- public.delete_organization(p_organization_id uuid, p_confirm_name text)
CREATE OR REPLACE FUNCTION public.delete_organization(p_organization_id uuid, p_confirm_name text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org public.organizations%rowtype;
  v_farm record;
  v_farms integer := 0;
  v_members integer := 0;
  v_requested boolean;
  v_accounts uuid[];
  v_accounts_deleted integer := 0;
begin
  if not app.is_platform_admin() then
    raise exception 'Réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  select * into v_org
  from public.organizations
  where id = p_organization_id
  for update;

  if not found then
    raise exception 'Organisation introuvable' using errcode = '22023';
  end if;

  if btrim(coalesce(p_confirm_name, '')) is distinct from btrim(v_org.name) then
    raise exception
      'Le nom saisi ne correspond pas à l’organisation' using errcode = '22023';
  end if;

  if app.organization_has_activity(p_organization_id) then
    if v_org.deletion_requested_at is null then
      raise exception
        'Le responsable de cette organisation n’a pas demandé sa suppression'
        using errcode = '22023';
    end if;

    if v_org.deletion_requested_at + app.deletion_delay() > now() then
      raise exception
        'Le délai d’annulation court encore : suppression possible à partir du %',
        to_char(
          (v_org.deletion_requested_at + app.deletion_delay()) at time zone 'UTC',
          'DD/MM/YYYY'
        )
        using errcode = '22023';
    end if;
  end if;

  v_requested := v_org.deletion_requested_at is not null
    and v_org.deletion_requested_at + app.deletion_delay() <= now();

  select count(*) into v_farms
    from public.farms where organization_id = p_organization_id;

  select count(*), coalesce(array_agg(user_id), '{}')
    into v_members, v_accounts
    from public.organization_members where organization_id = p_organization_id;

  insert into public.audit_log (
    actor_user_id, is_platform_actor, organization_id,
    action, entity_type, entity_id, before_data
  )
  values (
    (select auth.uid()), true, v_org.id,
    'delete', 'organization', v_org.id,
    to_jsonb(v_org) || jsonb_build_object('farms', v_farms, 'members', v_members)
  );

  for v_farm in
    select id from public.farms where organization_id = p_organization_id
  loop
    perform app.purge_farm_contents(v_farm.id);
  end loop;

  delete from public.organizations where id = p_organization_id;

  if v_requested then
    delete from auth.users u
     where u.id = any (v_accounts)
       and not exists (
         select 1 from app.platform_admins pa where pa.user_id = u.id
       )
       and not exists (
         select 1 from public.organization_members om where om.user_id = u.id
       );
    get diagnostics v_accounts_deleted = row_count;
  end if;

  return jsonb_build_object(
    'organization_id', v_org.id,
    'organization_name', v_org.name,
    'farms_deleted', v_farms,
    'members_removed', v_members,
    'accounts_deleted', v_accounts_deleted
  );
end;
$function$;

-- public.dismiss_notifications(p_ids uuid[])
CREATE OR REPLACE FUNCTION public.dismiss_notifications(p_ids uuid[])
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user  uuid := (select auth.uid());
  v_count integer;
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  if p_ids is null or cardinality(p_ids) = 0 then
    raise exception 'Aucune alerte désignée' using errcode = '22023';
  end if;

  update public.notifications n
     set dismissed_at = now(),
         read_at = coalesce(n.read_at, now())
   where n.user_id = v_user
     and n.dismissed_at is null
     and n.id = any (p_ids);

  get diagnostics v_count = row_count;
  return v_count;
end;
$function$;

-- public.egg_stock(p_farm_id uuid, p_on_date date)
CREATE OR REPLACE FUNCTION public.egg_stock(p_farm_id uuid, p_on_date date)
 RETURNS integer
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not app.has_farm_access(p_farm_id) then
    raise exception 'Ferme inaccessible' using errcode = '42501';
  end if;
  return (select low_count from app.egg_stock_low_point(p_farm_id, p_on_date));
end;
$function$;

-- public.fail_subscription_payment(p_provider text, p_provider_event_id text, p_reference text, p_status payment_status, p_reason text, p_payload jsonb)
CREATE OR REPLACE FUNCTION public.fail_subscription_payment(p_provider text, p_provider_event_id text, p_reference text, p_status payment_status DEFAULT 'failed'::payment_status, p_reason text DEFAULT NULL::text, p_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_paiement public.subscription_payments%rowtype;
begin
  if p_status not in ('failed', 'cancelled', 'expired', 'processing') then
    raise exception 'Statut d’échec inattendu : %', p_status
      using errcode = '22023';
  end if;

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

  if v_paiement.status in ('succeeded', 'refunded') then
    return jsonb_build_object('applied', false, 'reason', 'already_settled');
  end if;

  update public.subscription_payments
  set status = p_status,
      failure_reason = coalesce(p_reason, failure_reason),
      updated_at = now()
  where id = v_paiement.id;

  insert into public.subscription_events
    (organization_id, subscription_id, payment_id, event_type, provider,
     provider_event_id, amount, currency, payload)
  values
    (v_paiement.organization_id, v_paiement.subscription_id, v_paiement.id,
     case p_status
       when 'cancelled' then 'payment_cancelled'
       when 'processing' then 'payment_processing'
       else 'payment_failed'
     end,
     p_provider, p_provider_event_id,
     v_paiement.amount, v_paiement.currency,
     p_payload || jsonb_build_object('reason', p_reason, 'status', p_status));

  return jsonb_build_object('applied', true, 'status', p_status);
end;
$function$;

-- public.invitation_preview(p_token text)
CREATE OR REPLACE FUNCTION public.invitation_preview(p_token text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_email text;
  v_confirmed timestamptz;
  v_invitation record;
begin
  if v_user_id is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  select u.email, u.email_confirmed_at
  into v_email, v_confirmed
  from auth.users u
  where u.id = v_user_id;

  if v_confirmed is null then
    raise exception 'L’adresse de ce compte n’est pas confirmée'
      using errcode = '42501';
  end if;

  select * into v_invitation
  from public.invitations i
  where i.token_hash = encode(extensions.digest(p_token, 'sha256'), 'hex');

  if v_invitation.id is null then
    raise exception 'Invitation introuvable' using errcode = '42501';
  end if;

  if lower(btrim(v_email)) <> v_invitation.email then
    raise exception 'Cette invitation ne concerne pas ce compte'
      using errcode = '42501';
  end if;

  if v_invitation.status = 'expired'
     or (v_invitation.status = 'pending' and v_invitation.expires_at <= now())
  then
    raise exception 'Invitation expirée' using errcode = '22023';
  end if;

  if v_invitation.status <> 'pending' then
    raise exception 'Invitation déjà %', v_invitation.status
      using errcode = '55000';
  end if;

  return jsonb_build_object(
    'email', v_invitation.email,
    'organization_id', v_invitation.organization_id,
    'organization_name', (
      select o.name from public.organizations o
      where o.id = v_invitation.organization_id
    ),
    'role', v_invitation.role,
    'farm_id', v_invitation.farm_id,
    'farm_name', (
      select f.name from public.farms f where f.id = v_invitation.farm_id
    ),
    'expires_at', v_invitation.expires_at,
    -- Ce que l'ecran doit demander. Un compte cree par invitation n'a
    -- ni nom ni mot de passe ; un compte deja constitue n'a que
    -- l'invitation a confirmer.
    'profile_complete', coalesce(
      (select length(btrim(coalesce(p.full_name, ''))) > 0
       from public.profiles p where p.id = v_user_id),
      false
    )
  );
end;
$function$;

-- public.mark_notifications_read(p_ids uuid[])
CREATE OR REPLACE FUNCTION public.mark_notifications_read(p_ids uuid[] DEFAULT NULL::uuid[])
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
  v_count integer;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  update public.notifications n
     set read_at = now()
   where n.user_id = v_user
     and n.read_at is null
     and (p_ids is null or n.id = any (p_ids));

  get diagnostics v_count = row_count;
  return v_count;
end;
$function$;

-- public.merge_contacts(p_keep_id uuid, p_absorb_id uuid)
CREATE OR REPLACE FUNCTION public.merge_contacts(p_keep_id uuid, p_absorb_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_keep   public.contacts%rowtype;
  v_absorb public.contacts%rowtype;
begin
  select * into v_keep from public.contacts where id = p_keep_id for update;
  select * into v_absorb from public.contacts where id = p_absorb_id for update;

  if v_keep.id is null or v_absorb.id is null
     or v_keep.organization_id <> v_absorb.organization_id
     or not app.has_org_role(
       v_keep.organization_id, array['farm_manager']::public.org_role[]) then
    raise exception 'Seul le responsable fusionne deux fiches de son organisation'
      using errcode = '42501';
  end if;

  if v_keep.id = v_absorb.id then
    raise exception 'Une fiche ne se fusionne pas avec elle-même' using errcode = '22023';
  end if;

  update public.sales set contact_id = v_keep.id where contact_id = v_absorb.id;
  update public.expenses set contact_id = v_keep.id where contact_id = v_absorb.id;
  update public.receivable_reminders set contact_id = v_keep.id where contact_id = v_absorb.id;

  update public.contacts
     set is_customer = v_keep.is_customer or v_absorb.is_customer,
         is_supplier = v_keep.is_supplier or v_absorb.is_supplier,
         phone       = coalesce(v_keep.phone, v_absorb.phone),
         locality    = coalesce(v_keep.locality, v_absorb.locality),
         notes       = nullif(concat_ws(E'\n', v_keep.notes, v_absorb.notes), '')
   where id = v_keep.id;

  delete from public.contacts where id = v_absorb.id;
end;
$function$;

-- public.organization_currency_locked()
CREATE OR REPLACE FUNCTION public.organization_currency_locked()
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'Aucune organisation active'
      using errcode = '42501';
  end if;

  return app.organization_has_amounts(v_org);
end;
$function$;

-- public.organization_deletion_status()
CREATE OR REPLACE FUNCTION public.organization_deletion_status()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
  v_row  public.organizations%rowtype;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  select o.* into v_row
  from public.organization_members om
  join public.organizations o on o.id = om.organization_id
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if not found then
    raise exception 'Aucune organisation active'
      using errcode = '42501';
  end if;

  return app.deletion_status(v_row);
end;
$function$;

-- public.platform_dashboard()
CREATE OR REPLACE FUNCTION public.platform_dashboard()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_now    timestamptz := now();
  v_month  timestamptz :=
    date_trunc('month', v_now at time zone 'UTC') at time zone 'UTC';
  v_result jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'Réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  with
  -- Toute saisie d'exploitation, réduite à « qui, quand, quoi ».
  entries as (
    select organization_id, created_at, 'collections' as kind
      from public.egg_collections
    union all
    select organization_id, created_at, 'livestock_events'
      from public.livestock_events
    union all
    select organization_id, created_at, 'inventory_movements'
      from public.inventory_movements
    union all
    select organization_id, created_at, 'sales' from public.sales
    union all
    select organization_id, created_at, 'expenses' from public.expenses
  ),
  -- L'état lu comme le verrou d'écriture le lit : un essai échu reste
  -- `trialing` dans la table, il est pourtant fermé.
  states as (
    select
      o.id,
      case
        when exists (
          select 1 from public.billing_exemptions x
           where x.organization_id = o.id) then 'exempt'
        when s.id is null then 'none'
        when app.organization_write_locked(o.id) then 'locked'
        else s.status::text
      end as state,
      s.current_period_end,
      coalesce(s.cancel_at_period_end, false) as cancelling
    from public.organizations o
    left join public.subscriptions s on s.organization_id = o.id
  ),
  paid as (
    select p.organization_id, p.amount, p.currency::text as currency,
           p.billing_interval, p.settled_at, p.provider
      from public.subscription_payments p
     where p.status = 'succeeded'
  ),
  -- Le revenu mensuel récurrent : le dernier règlement de chaque
  -- abonnement ouvert, ramené au mois.
  recurring as (
    select distinct on (p.organization_id)
           p.currency,
           case when p.billing_interval = 'year'
                then round(p.amount / 12, 2) else p.amount end as monthly
      from paid p
      join states st on st.id = p.organization_id
     where st.state in ('active', 'past_due')
     order by p.organization_id, p.settled_at desc
  ),
  months as (
    select generate_series(
             v_month - interval '11 months', v_month, interval '1 month'
           ) as month_start
  )
  select jsonb_build_object(
    'generated_at', v_now,

    'customers', jsonb_build_object(
      'total', (select count(*) from public.organizations),
      'new_30d', (
        select count(*) from public.organizations o
         where o.created_at > v_now - interval '30 days'),
      'new_previous_30d', (
        select count(*) from public.organizations o
         where o.created_at >  v_now - interval '60 days'
           and o.created_at <= v_now - interval '30 days'),
      -- « Activé » : une première collecte enregistrée (ADR-026).
      'activated', (
        select count(distinct c.organization_id)
          from public.egg_collections c),
      'active_7d', (
        select count(distinct e.organization_id) from entries e
         where e.created_at > v_now - interval '7 days'),
      'active_30d', (
        select count(distinct e.organization_id) from entries e
         where e.created_at > v_now - interval '30 days'),
      'paying', (select count(distinct p.organization_id) from paid p),
      'farms', (select count(*) from public.farms f where f.is_active),
      'members', (
        select count(*) from public.organization_members m
         where m.status = 'active')
    ),

    'subscriptions', jsonb_build_object(
      'trialing', (select count(*) from states where state = 'trialing'),
      'active',   (select count(*) from states where state = 'active'),
      'past_due', (select count(*) from states where state = 'past_due'),
      'locked',   (select count(*) from states where state = 'locked'),
      'none',     (select count(*) from states where state = 'none'),
      -- Accès offert par l'équipe : ni payant, ni échu, ni sans abonnement.
      'exempt',   (select count(*) from states where state = 'exempt'),
      'trials_ending_7d', (
        select count(*) from states
         where state = 'trialing'
           and current_period_end <= v_now + interval '7 days'),
      'cancelling', (
        select count(*) from states
         where state in ('active', 'past_due') and cancelling)
    ),

    'revenue', (
      select coalesce(jsonb_agg(r order by r ->> 'currency'), '[]'::jsonb)
      from (
        select jsonb_build_object(
                 'currency', p.currency,
                 'total', sum(p.amount),
                 'payments', count(*),
                 'this_month',
                   coalesce(sum(p.amount)
                     filter (where p.settled_at >= v_month), 0),
                 'last_month',
                   coalesce(sum(p.amount) filter (
                     where p.settled_at >= v_month - interval '1 month'
                       and p.settled_at <  v_month), 0),
                 'mrr', coalesce((
                   select sum(rc.monthly) from recurring rc
                    where rc.currency = p.currency), 0)
               ) as r
          from paid p
         group by p.currency
      ) per_currency
    ),

    'refunds', (
      select count(*) from public.subscription_payments p
       where p.status = 'refunded'),

    -- Douze mois, y compris ceux où rien ne s'est passé.
    'months', (
      select jsonb_agg(
               jsonb_build_object(
                 'month', to_char(m.month_start at time zone 'UTC',
                                  'YYYY-MM'),
                 'signups', (
                   select count(*) from public.organizations o
                    where o.created_at >= m.month_start
                      and o.created_at <  m.month_start + interval '1 month'),
                 'revenue', (
                   select coalesce(
                            jsonb_object_agg(x.currency, x.amount),
                            '{}'::jsonb)
                     from (
                       select p.currency, sum(p.amount) as amount
                         from paid p
                        where p.settled_at >= m.month_start
                          and p.settled_at <
                              m.month_start + interval '1 month'
                        group by p.currency
                     ) x)
               ) order by m.month_start)
        from months m
    ),

    'usage_30d', (
      select jsonb_build_object(
        'collections',
          count(*) filter (where e.kind = 'collections'),
        'livestock_events',
          count(*) filter (where e.kind = 'livestock_events'),
        'inventory_movements',
          count(*) filter (where e.kind = 'inventory_movements'),
        'sales',    count(*) filter (where e.kind = 'sales'),
        'expenses', count(*) filter (where e.kind = 'expenses'))
        from entries e
       where e.created_at > v_now - interval '30 days'
    ),

    'recent_payments', (
      select coalesce(jsonb_agg(l.line order by l.settled_at desc),
                      '[]'::jsonb)
      from (
        select p.settled_at,
               jsonb_build_object(
                 'organization', o.name,
                 'amount', p.amount,
                 'currency', p.currency,
                 'provider', p.provider,
                 'settled_at', p.settled_at
               ) as line
          from paid p
          join public.organizations o on o.id = p.organization_id
         order by p.settled_at desc
         limit 10
      ) l
    )
  )
  into v_result;

  return v_result;
end;
$function$;

-- public.platform_organizations()
CREATE OR REPLACE FUNCTION public.platform_organizations()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_result jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'Réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(entry order by entry ->> 'name'), '[]'::jsonb)
  into v_result
  from (
    select jsonb_build_object(
             'id', o.id,
             'name', o.name,
             'slug', o.slug,
             'created_at', o.created_at,
             'legal_name', o.legal_name,
             'legal_form', o.legal_form,
             'tax_id', o.tax_id,
             'trade_register', o.trade_register,
             'tax_regime', o.tax_regime,
             'address', o.address,
             'phone', o.phone,
             'contact_email', o.contact_email,
             'farms', (
               select coalesce(
                 jsonb_agg(
                   jsonb_build_object(
                     'id', f.id, 'name', f.name, 'is_active', f.is_active
                   ) order by f.name
                 ), '[]'::jsonb)
               from public.farms f
               where f.organization_id = o.id
             ),
             'members', (
               select coalesce(
                 jsonb_agg(
                   jsonb_build_object(
                     'user_id', m.user_id,
                     'email', pr.email,
                     'full_name', pr.full_name,
                     'role', m.role,
                     'status', m.status,
                     'joined_at', m.created_at
                   ) order by m.created_at
                 ), '[]'::jsonb)
               from public.organization_members m
               left join public.profiles pr on pr.id = m.user_id
               where m.organization_id = o.id
             ),
             'pending_invitations', (
               select count(*)
               from public.invitations i
               where i.organization_id = o.id
                 and i.status = 'pending'
                 and i.expires_at > now()
             )
           ) as entry
    from public.organizations o
  ) rows;

  return v_result;
end;
$function$;

-- public.provision_organization(p_name text, p_manager_email text, p_farm_name text, p_slug text)
CREATE OR REPLACE FUNCTION public.provision_organization(p_name text, p_manager_email text, p_farm_name text DEFAULT NULL::text, p_slug text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user_id uuid := (select auth.uid());
  v_organization_id uuid;
  v_farm_id uuid;
  v_slug text;
  v_invitation jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'Réservé à l’équipe plateforme' using errcode = '42501';
  end if;

  if length(btrim(coalesce(p_name, ''))) = 0 then
    raise exception 'Le nom de l’organisation est obligatoire'
      using errcode = '22023';
  end if;

  -- Identifiant lisible derive du nom, si l'appelant n'en fournit pas.
  v_slug := coalesce(
    nullif(btrim(lower(p_slug)), ''),
    regexp_replace(
      regexp_replace(lower(btrim(p_name)), '[^a-z0-9]+', '-', 'g'),
      '(^-+|-+$)', '', 'g'
    )
  );

  if exists (select 1 from public.organizations o where o.slug = v_slug) then
    v_slug := v_slug || '-' || substr(gen_random_uuid()::text, 1, 6);
  end if;

  insert into public.organizations (name, slug, created_by)
  values (btrim(p_name), v_slug, v_user_id)
  returning id into v_organization_id;

  if length(btrim(coalesce(p_farm_name, ''))) > 0 then
    insert into public.farms (organization_id, name, created_by)
    values (v_organization_id, btrim(p_farm_name), v_user_id)
    returning id into v_farm_id;
  end if;

  v_invitation := public.create_invitation(
    p_email => p_manager_email,
    p_role => 'farm_manager',
    p_farm_id => null,
    p_valid_for => interval '14 days',
    p_organization_id => v_organization_id
  );

  return jsonb_build_object(
    'organization_id', v_organization_id,
    'organization_name', btrim(p_name),
    'slug', v_slug,
    'farm_id', v_farm_id,
    'invitation', v_invitation
  );
end;
$function$;

-- public.purge_closed_invitations()
CREATE OR REPLACE FUNCTION public.purge_closed_invitations()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org uuid;
  v_deleted integer;
begin
  select organization_id into v_org
  from public.organization_members
  where user_id = (select auth.uid())
    and role = 'farm_manager'
    and status = 'active'
  limit 1;

  if v_org is null then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  with removed as (
    delete from public.invitations
    where organization_id = v_org
      and (
        status in ('revoked', 'expired')
        or (status = 'pending' and expires_at <= now())
      )
    returning 1
  )
  select count(*) into v_deleted from removed;

  return v_deleted;
end;
$function$;

-- public.record_farm_transfer(p_from_farm uuid, p_to_farm uuid, p_quantity integer, p_occurred_on date, p_operation_id uuid, p_notes text, p_category livestock_category)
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

  -- ON N'ENVOIE QUE DEPUIS UNE FERME OU L'ON TRAVAILLE. La ferme qui
  -- recoit, elle, n'a qu'a etre de la meme organisation : c'est le sens
  -- meme d'un transfert, et l'exiger dans le perimetre de l'appelant
  -- rendrait impossible d'envoyer vers une ferme qu'il ne suit pas.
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

  -- IDEMPOTENCE (question 2 des neuf). Rejouee avec le meme
  -- `operation_id` -- reseau coupe au mauvais moment, bouton touche deux
  -- fois -- la fonction rend le transfert deja enregistre au lieu d'en
  -- creer un second.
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

  -- ON N'ENVOIE PAS PLUS DE POULES QU'IL N'Y EN A, DANS CETTE CATEGORIE.
  select coalesce(p.current_count, 0)
    into v_present
  from public.farm_populations p
  where p.farm_id = p_from_farm
    and p.category = p_category;

  if coalesce(v_present, 0) < p_quantity then
    raise exception 'La ferme d’origine ne compte que % bêtes de cette catégorie',
      coalesce(v_present, 0)
      using errcode = '22023';
  end if;

  -- LES DEUX COTES, DANS LA MEME INSTRUCTION. Une seule reussit ou
  -- aucune : c'est ce qui rend un envoi sans reception impossible.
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

-- public.record_laying_start(p_farm_id uuid, p_quantity integer, p_occurred_on date, p_operation_id uuid, p_notes text)
CREATE OR REPLACE FUNCTION public.record_laying_start(p_farm_id uuid, p_quantity integer, p_occurred_on date, p_operation_id uuid, p_notes text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_group    uuid := gen_random_uuid();
  v_present  integer;
  v_existing public.livestock_events%rowtype;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  if p_quantity is null or p_quantity <= 0 then
    raise exception 'La quantité mise en ponte doit être positive'
      using errcode = '22023';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  -- LE GESTIONNAIRE SEUL. Le responsable garde arrivage, reforme et
  -- transfert ; la mise en ponte est un constat de terrain, comme la
  -- mortalite (ADR-020, ADR-021).
  -- Le bloc Collecte et cheptel, quel que soit le role (ADR-027).
  if v_org is null or not app.has_duty(v_org, 'collection') then
    raise exception 'Ce geste n’appartient pas à votre rôle'
      using errcode = '42501';
  end if;

  if not (p_farm_id = any (app.current_user_farm_ids())) then
    raise exception 'Ferme hors de votre périmètre'
      using errcode = '42501';
  end if;

  -- IDEMPOTENCE (question 2 des neuf). Un double appui n'envoie pas 460
  -- poules deux fois.
  select * into v_existing
  from public.livestock_events e
  where e.organization_id = v_org
    and e.operation_id = p_operation_id
  limit 1;

  if found then
    return jsonb_build_object(
      'group_id', v_existing.transfer_group_id,
      'created', false
    );
  end if;

  -- ON NE MET PAS EN PONTE DES POUSSINS QUI N'Y SONT PAS -- NI CE JOUR-LA,
  -- NI APRES.
  --
  -- La saisie remonte sans limite vers le passe (ADR-015), donc une mise
  -- en ponte peut etre datee d'avant des mortalites deja enregistrees.
  -- Controler le seul effectif du jour du geste laisserait l'effectif
  -- poussins passer sous zero quelques jours plus tard, et cette valeur
  -- negative se propagerait a tous les taux qui en dependent.
  --
  -- On prend donc le MINIMUM de l'effectif poussins a partir de cette
  -- date : les seules dates ou il peut baisser sont celles qui portent
  -- deja un evenement.
  select min(public.farm_population_at(p_farm_id, d.jour, 'chick'))
    into v_present
  from (
    select p_occurred_on as jour
    union
    select distinct e.occurred_on
      from public.livestock_events e
     where e.farm_id = p_farm_id
       and e.category = 'chick'
       and e.occurred_on >= p_occurred_on
  ) d;

  if coalesce(v_present, 0) < p_quantity then
    raise exception 'La ferme ne compte que % poussins disponibles à partir du %',
      coalesce(v_present, 0), to_char(p_occurred_on, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;

  insert into public.livestock_events
    (organization_id, farm_id, category, event_type, quantity, occurred_on,
     transfer_group_id, notes, operation_id, created_by)
  values
    (v_org, p_farm_id, 'chick', 'laying_start_out', p_quantity, p_occurred_on,
     v_group, p_notes, p_operation_id, v_user),
    (v_org, p_farm_id, 'layer', 'laying_start_in', p_quantity, p_occurred_on,
     v_group, p_notes, gen_random_uuid(), v_user);

  return jsonb_build_object('group_id', v_group, 'created', true);
end;
$function$;

-- public.record_provider_renewal(p_provider text, p_provider_event_id text, p_provider_subscription_id text, p_provider_payment_id text, p_amount numeric, p_currency currency_code, p_period_end timestamp with time zone, p_payload jsonb)
CREATE OR REPLACE FUNCTION public.record_provider_renewal(p_provider text, p_provider_event_id text, p_provider_subscription_id text, p_provider_payment_id text, p_amount numeric, p_currency currency_code, p_period_end timestamp with time zone, p_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_sub      public.subscriptions%rowtype;
  v_paiement public.subscription_payments%rowtype;
begin
  if p_provider_payment_id is null or p_period_end is null then
    raise exception 'Facture ou fin de période absente' using errcode = '22023';
  end if;

  if p_provider_event_id is not null and exists (
    select 1 from public.subscription_events
    where provider = p_provider and provider_event_id = p_provider_event_id
  ) then
    return jsonb_build_object('applied', false, 'reason', 'already_applied');
  end if;

  select * into v_sub
  from public.subscriptions
  where provider = p_provider
    and provider_subscription_id = p_provider_subscription_id
  for update;

  if not found then
    return jsonb_build_object('applied', false, 'reason', 'unknown_subscription');
  end if;

  insert into public.subscription_payments
    (organization_id, subscription_id, plan_id, provider, reference,
     payment_type, status, amount, currency, billing_interval,
     provider_payment_id, expires_at, metadata)
  select v_sub.organization_id, v_sub.id, v_sub.plan_id, p_provider,
         app.new_payment_reference(), 'subscription_renewal', 'pending',
         coalesce(p_amount, 0), p_currency, p.billing_interval,
         p_provider_payment_id, now(),
         jsonb_build_object('plan_code', p.code)
  from public.plans p
  where p.id = v_sub.plan_id
  on conflict (provider, provider_payment_id)
    where provider_payment_id is not null
    do nothing;

  select * into v_paiement
  from public.subscription_payments
  where provider = p_provider
    and provider_payment_id = p_provider_payment_id;

  return public.settle_subscription_payment(
    p_provider, p_provider_event_id, v_paiement.reference,
    p_provider_payment_id, p_amount, p_currency, p_payload,
    p_period_end, p_provider_subscription_id);
end;
$function$;

-- public.record_receivable_reminder(p_contact_id uuid, p_channel text, p_operation_id uuid)
CREATE OR REPLACE FUNCTION public.record_receivable_reminder(p_contact_id uuid, p_channel text, p_operation_id uuid)
 RETURNS TABLE(id uuid, outstanding_amount numeric, currency currency_code, created_at timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org        uuid;
  v_phone      text;
  v_amount     numeric;
  v_currency   public.currency_code;
  v_currencies integer;
begin
  select c.organization_id, c.phone into v_org, v_phone
  from public.contacts c
  where c.id = p_contact_id;

  if v_org is null
     or not (
       app.has_duty(v_org, 'sales')
       or app.has_org_role(v_org, array['farm_manager']::public.org_role[])
     ) then
    raise exception 'Ce geste n’appartient pas à votre rôle' using errcode = '42501';
  end if;

  return query
    select r.id, r.outstanding_amount, r.currency, r.created_at
    from public.receivable_reminders r
    where r.organization_id = v_org and r.operation_id = p_operation_id;
  if found then
    return;
  end if;

  if v_phone is null then
    raise exception 'Ajoutez un numéro à la fiche pour relancer ce client'
      using errcode = '22023';
  end if;

  select sum(b.outstanding_amount), min(b.currency), count(distinct b.currency)
    into v_amount, v_currency, v_currencies
  from public.sale_balances b
  where b.contact_id = p_contact_id
    and b.organization_id = v_org
    and b.outstanding_amount > 0
    and app.has_farm_access(b.farm_id);

  if coalesce(v_amount, 0) <= 0 then
    raise exception 'Ce client ne doit rien dans vos fermes' using errcode = '22023';
  end if;

  -- La devise se fixe avant le premier montant (ADR-033) : deux devises
  -- ne devraient jamais se croiser. Si cela arrive, on ne les additionne pas.
  if v_currencies > 1 then
    raise exception 'Les ventes de ce client sont dans plusieurs devises'
      using errcode = '22023';
  end if;

  return query
    insert into public.receivable_reminders as r
      (organization_id, contact_id, channel, outstanding_amount, currency,
       operation_id, created_by)
    values
      (v_org, p_contact_id, p_channel, v_amount, v_currency,
       p_operation_id, (select auth.uid()))
    returning r.id, r.outstanding_amount, r.currency, r.created_at;
end;
$function$;

-- public.refresh_notifications()
CREATE OR REPLACE FUNCTION public.refresh_notifications()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_role     public.org_role;
  v_today    date;
  v_midnight timestamptz;
  v_due      integer;
  v_farms    uuid[];
  v_created  integer := 0;
  v_batch    integer;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id, om.role
    into v_org, v_role
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_org is null then
    return 0;
  end if;

  select (now() at time zone o.timezone)::date,
         date_trunc('day', now() at time zone o.timezone)
           at time zone o.timezone,
         o.receivable_due_days
    into v_today, v_midnight, v_due
  from public.organizations o
  where o.id = v_org;

  v_farms := app.current_user_farm_ids();

  if cardinality(v_farms) = 0 then
    return 0;
  end if;

  -- --- Ce qui n'est plus vrai s'efface ----------------------------------
  --
  -- Seules les alertes visibles : une alerte supprimée par son
  -- destinataire reste, elle sert de garde contre un doublon (ADR-041).
  delete from public.notifications n
   where n.user_id = v_user
     and n.dismissed_at is null
     and (
       (n.kind = 'inventory_low' and not exists (
          select 1
            from public.inventory_items i
            left join public.inventory_levels l
              on l.item_id = i.id and l.farm_id = i.farm_id
           where i.id = n.subject_id
             and i.is_active
             and i.reorder_threshold is not null
             and coalesce(l.current_quantity, 0) <= i.reorder_threshold))
       or (n.kind = 'receivable_overdue' and not exists (
          select 1 from public.sale_balances b
           where b.sale_id = n.subject_id
             and b.outstanding_amount > 0))
       or (n.kind = 'collection_missing' and (
          exists (
            select 1 from public.egg_collections c
             where c.farm_id = n.subject_id
               and c.collection_date = n.occurred_on)
          or public.farm_population_at(n.subject_id, n.occurred_on, 'layer') <= 0))
     );

  -- --- Rupture de stock ------------------------------------------------
  if app.notification_enabled(v_user, v_org, 'inventory_low', 'in_app', v_role)
  then
    -- Celle qui tient encore porte le chiffre d'aujourd'hui.
    update public.notifications n
       set body = 'Il reste ' || app.french_number(coalesce(l.current_quantity, 0))
                  || ' ' || i.unit || ' sur un seuil de '
                  || app.french_number(i.reorder_threshold)
                  || ' ' || i.unit || ' à ' || f.name || '.'
      from public.inventory_items i
      join public.farms f on f.id = i.farm_id
      left join public.inventory_levels l
        on l.item_id = i.id and l.farm_id = i.farm_id
     where n.user_id = v_user
       and n.kind = 'inventory_low'
       and n.dismissed_at is null
       and n.subject_id = i.id;

    insert into public.notifications
      (organization_id, farm_id, user_id, kind, subject_id, occurred_on,
       title, body)
    select
      i.organization_id,
      i.farm_id,
      v_user,
      'inventory_low',
      i.id,
      v_today,
      'Stock bas : ' || i.name,
      'Il reste ' || app.french_number(coalesce(l.current_quantity, 0))
        || ' ' || i.unit || ' sur un seuil de '
        || app.french_number(i.reorder_threshold)
        || ' ' || i.unit || ' à ' || f.name || '.'
    from public.inventory_items i
    join public.farms f on f.id = i.farm_id
    left join public.inventory_levels l
      on l.item_id = i.id and l.farm_id = i.farm_id
    where i.organization_id = v_org
      and i.farm_id = any (v_farms)
      and i.is_active
      and i.reorder_threshold is not null
      and coalesce(l.current_quantity, 0) <= i.reorder_threshold
      and not exists (
        select 1
        from public.notifications n
        where n.user_id = v_user
          and n.kind = 'inventory_low'
          and n.subject_id = i.id
          and (n.read_at is null or n.dismissed_at >= v_midnight)
      )
    on conflict on constraint notifications_once do nothing;

    get diagnostics v_batch = row_count;
    v_created := v_created + v_batch;
  end if;

  -- --- Créance en retard -----------------------------------------------
  if app.notification_enabled(v_user, v_org, 'receivable_overdue', 'in_app',
                              v_role)
  then
    insert into public.notifications
      (organization_id, farm_id, user_id, kind, subject_id, occurred_on,
       title, body)
    select
      b.organization_id,
      b.farm_id,
      v_user,
      'receivable_overdue',
      b.sale_id,
      v_today,
      'Créance en retard : ' || coalesce(b.customer_name, 'client sans nom'),
      app.french_number(b.outstanding_amount) || ' '
        || b.currency::text || ' restent dus depuis la vente du '
        || to_char(b.occurred_on, 'DD/MM/YYYY') || '.'
    from public.sale_balances b
    where b.organization_id = v_org
      and b.farm_id = any (v_farms)
      and b.outstanding_amount > 0
      and b.occurred_on <= v_today - v_due
      and not exists (
        select 1
        from public.notifications n
        where n.user_id = v_user
          and n.kind = 'receivable_overdue'
          and n.subject_id = b.sale_id
          and (n.read_at is null or n.dismissed_at >= v_midnight)
      )
    on conflict on constraint notifications_once do nothing;

    get diagnostics v_batch = row_count;
    v_created := v_created + v_batch;
  end if;

  -- --- Collecte non saisie ---------------------------------------------
  --
  -- Sept jours en arrière, le jour en cours exclu : la collecte se fait
  -- quand on ramasse. Un jour n'est réclamé que si la ferme comptait des
  -- pondeuses CE jour-là : avant la mise en place, aucune bête ne pondait.
  if app.notification_enabled(v_user, v_org, 'collection_missing', 'in_app',
                              v_role)
  then
    insert into public.notifications
      (organization_id, farm_id, user_id, kind, subject_id, occurred_on,
       title, body)
    select
      f.organization_id,
      f.id,
      v_user,
      'collection_missing',
      f.id,
      jour::date,
      'Collecte non saisie à ' || f.name,
      'Aucune collecte n’a été enregistrée pour la journée du '
        || to_char(jour::date, 'DD/MM/YYYY') || '.'
    from public.farms f
    cross join lateral generate_series(v_today - 7, v_today - 1,
                                       interval '1 day') as jour
    where f.organization_id = v_org
      and f.id = any (v_farms)
      and public.farm_population_at(f.id, jour::date, 'layer') > 0
      and not exists (
        select 1
        from public.egg_collections c
        where c.farm_id = f.id
          and c.collection_date = jour::date
      )
      and not exists (
        select 1
        from public.notifications n
        where n.user_id = v_user
          and n.kind = 'collection_missing'
          and n.subject_id = f.id
          and n.occurred_on = jour::date
      )
    on conflict on constraint notifications_once do nothing;

    get diagnostics v_batch = row_count;
    v_created := v_created + v_batch;
  end if;

  return v_created;
end;
$function$;

-- public.remove_member(p_user_id uuid)
CREATE OR REPLACE FUNCTION public.remove_member(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select auth.uid());
  v_actor_org uuid;
  v_member public.organization_members%rowtype;
  v_managers integer;
  v_name text;
begin
  if v_actor is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  -- L'ORGANISATION DE L'APPELANT D'ABORD. C'est elle qui borne tout ce
  -- qui suit : sans elle, rien n'est cherche, donc rien n'est revele.
  select om.organization_id
    into v_actor_org
  from public.organization_members om
  where om.user_id = v_actor
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_actor_org is null then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  -- La recherche est BORNEE a cette organisation. Un identifiant d'un
  -- autre client rend « membre introuvable » exactement comme un
  -- identifiant qui n'existe nulle part : les deux cas sont
  -- indistinguables de l'exterieur.
  select * into v_member
  from public.organization_members
  where user_id = p_user_id
    and organization_id = v_actor_org;

  if not found then
    raise exception 'Membre introuvable' using errcode = '22023';
  end if;

  if p_user_id = v_actor then
    raise exception 'Vous ne pouvez pas vous retirer vous-même'
      using errcode = '22023';
  end if;

  if v_member.role = 'farm_manager' and v_member.status = 'active' then
    select count(*) into v_managers
    from public.organization_members
    where organization_id = v_member.organization_id
      and role = 'farm_manager'
      and status = 'active';

    if v_managers <= 1 then
      raise exception
        'Dernier responsable actif : nommez-en un autre avant de le retirer'
        using errcode = '22023';
    end if;
  end if;

  select full_name into v_name from public.profiles where id = p_user_id;

  -- LA TRACE PRECEDE LA SUPPRESSION. Ecrite apres, elle porterait sur des
  -- lignes qui n'existent plus, et « qui a retire Mamadou » n'aurait plus
  -- de reponse.
  insert into public.audit_log (
    actor_user_id, organization_id, action, entity_type, entity_id,
    before_data
  )
  values (
    v_actor, v_member.organization_id, 'delete', 'organization_member',
    p_user_id,
    to_jsonb(v_member) || jsonb_build_object('full_name', v_name)
  );

  delete from public.farm_members
   where user_id = p_user_id and organization_id = v_member.organization_id;

  delete from public.organization_members
   where user_id = p_user_id and organization_id = v_member.organization_id;

  return jsonb_build_object(
    'user_id', p_user_id,
    'organization_id', v_member.organization_id
  );
end;
$function$;

-- public.request_organization_deletion(p_user_id uuid)
CREATE OR REPLACE FUNCTION public.request_organization_deletion(p_user_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org uuid;
  v_row public.organizations%rowtype;
begin
  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = p_user_id
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_row
  from public.organizations o
  where o.id = v_org
  for update;

  -- Une seconde demande ne repousse pas l'echeance de la premiere.
  if v_row.deletion_requested_at is null then
    perform set_config('wousson.deletion_request', 'on', true);
    update public.organizations o
       set deletion_requested_at = now(),
           deletion_requested_by = p_user_id
     where o.id = v_org
    returning * into v_row;
    perform set_config('wousson.deletion_request', 'off', true);
  end if;

  return app.deletion_status(v_row);
end;
$function$;

-- public.request_subscription_cancellation(p_cancel boolean, p_organization_id uuid)
CREATE OR REPLACE FUNCTION public.request_subscription_cancellation(p_cancel boolean DEFAULT true, p_organization_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org uuid;
  v_sub public.subscriptions%rowtype;
begin
  v_org := coalesce(p_organization_id, (
    select om.organization_id
    from public.organization_members om
    where om.user_id = (select auth.uid())
      and om.status = 'active'
      and om.role = 'farm_manager'
    limit 1
  ));

  if v_org is null
     or not app.has_org_role(v_org, array['farm_manager']::public.org_role[])
  then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_sub
  from public.subscriptions
  where organization_id = v_org
  for update;

  if not found then
    raise exception 'Aucun abonnement à résilier' using errcode = '22023';
  end if;

  -- Changer la base seule laisserait le prelevement courir.
  if v_sub.provider_subscription_id is not null
     and v_sub.status in ('trialing', 'active', 'past_due')
  then
    raise exception
      'Cet abonnement se résilie depuis « Gérer mon abonnement ».'
      using errcode = '22023';
  end if;

  update public.subscriptions
  set cancel_at_period_end = p_cancel, updated_at = now()
  where id = v_sub.id
  returning * into v_sub;

  return jsonb_build_object(
    'cancel_at_period_end', v_sub.cancel_at_period_end,
    'current_period_end',   v_sub.current_period_end
  );
end;
$function$;

-- public.set_home_layout(p_order text[], p_hidden text[])
CREATE OR REPLACE FUNCTION public.set_home_layout(p_order text[], p_hidden text[])
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_card text;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'Aucune organisation active'
      using errcode = '42501';
  end if;

  -- Un nom de carte, pas un texte libre : la ligne ne sert qu'a ranger.
  foreach v_card in array coalesce(p_order, '{}') || coalesce(p_hidden, '{}')
  loop
    if v_card !~ '^[a-z][a-z_]{0,31}$' then
      raise exception 'Disposition de l’accueil invalide'
        using errcode = '22023';
    end if;
  end loop;

  if cardinality(coalesce(p_order, '{}')) > 32
     or cardinality(coalesce(p_hidden, '{}')) > 32
     or (select count(distinct c) from unnest(p_order) c)
        <> cardinality(coalesce(p_order, '{}')) then
    raise exception 'Disposition de l’accueil invalide'
      using errcode = '22023';
  end if;

  insert into public.home_layouts
    (user_id, organization_id, card_order, hidden_cards)
  values (v_user, v_org, coalesce(p_order, '{}'), coalesce(p_hidden, '{}'))
  on conflict (user_id, organization_id) do update
    set card_order   = excluded.card_order,
        hidden_cards = excluded.hidden_cards,
        updated_at   = now();
end;
$function$;

-- public.set_member_duties(p_user_id uuid, p_duties member_duty[])
CREATE OR REPLACE FUNCTION public.set_member_duties(p_user_id uuid, p_duties member_duty[])
 RETURNS member_duty[]
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_actor uuid := (select auth.uid());
  v_org   uuid;
  v_id    uuid;
  v_duties public.member_duty[];
begin
  if v_actor is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  if p_duties is null then
    raise exception 'Précisez les blocs de gestes' using errcode = '22023';
  end if;

  select om.organization_id into v_org
  from public.organization_members om
  where om.user_id = v_actor
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select om.id into v_id
  from public.organization_members om
  where om.organization_id = v_org
    and om.user_id = p_user_id;

  if v_id is null then
    raise exception 'Ce compte n’est pas membre de votre organisation'
      using errcode = '42501';
  end if;

  -- Sans doublon, dans l'ordre du type : deux listes egales s'ecrivent
  -- pareil, et le journal ne note pas un changement qui n'en est pas un.
  select coalesce(array_agg(d order by d), array[]::public.member_duty[])
    into v_duties
  from (select distinct unnest(p_duties) as d) x;

  update public.organization_members
     set duties = v_duties
   where id = v_id
     and duties is distinct from v_duties;

  return v_duties;
end;
$function$;

-- public.set_notification_preference(p_kind notification_kind, p_channel notification_channel, p_enabled boolean)
CREATE OR REPLACE FUNCTION public.set_notification_preference(p_kind notification_kind, p_channel notification_channel, p_enabled boolean)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_role public.org_role;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id, om.role
    into v_org, v_role
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'Aucune organisation active'
      using errcode = '42501';
  end if;

  -- UN ROLE NE S'ABONNE PAS A CE QUI NE LE REGARDE PAS. Sans ce garde,
  -- un agent pourrait activer les creances par un appel direct et lire,
  -- dans le titre de l'alerte, le nom d'un client et un montant.
  if not (v_role = any (app.notification_audience(p_kind))) then
    raise exception 'Cette alerte ne concerne pas votre rôle'
      using errcode = '42501';
  end if;

  insert into public.notification_preferences
    (organization_id, user_id, kind, channel, enabled)
  values (v_org, v_user, p_kind, p_channel, p_enabled)
  on conflict (user_id, organization_id, kind, channel) do update
    set enabled = excluded.enabled,
        updated_at = now();
end;
$function$;

-- public.set_operational_settings(p_receivable_due_days integer)
CREATE OR REPLACE FUNCTION public.set_operational_settings(p_receivable_due_days integer DEFAULT NULL::integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_row  public.organizations%rowtype;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  update public.organizations o
     set receivable_due_days = coalesce(
           p_receivable_due_days, o.receivable_due_days)
   where o.id = v_org
  returning * into v_row;

  return jsonb_build_object(
    'receivable_due_days', v_row.receivable_due_days
  );
end;
$function$;

-- public.set_organization_currency(p_currency currency_code)
CREATE OR REPLACE FUNCTION public.set_organization_currency(p_currency currency_code)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_row  public.organizations%rowtype;
begin
  if v_user is null then
    raise exception 'Authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_row
  from public.organizations o
  where o.id = v_org
  for update;

  -- La meme devise une seconde fois ne change rien, verrou ou non.
  if v_row.default_currency = p_currency then
    return jsonb_build_object('currency', v_row.default_currency);
  end if;

  if app.organization_has_amounts(v_org) then
    raise exception 'La devise ne se change plus : des montants sont déjà enregistrés en %',
      v_row.default_currency
      using errcode = '23514';
  end if;

  update public.organizations o
     set default_currency = p_currency
   where o.id = v_org
  returning * into v_row;

  return jsonb_build_object('currency', v_row.default_currency);
end;
$function$;

-- public.set_subscription(p_organization_id uuid, p_plan_code text, p_status subscription_status, p_period_end timestamp with time zone, p_provider text, p_provider_ref text)
CREATE OR REPLACE FUNCTION public.set_subscription(p_organization_id uuid, p_plan_code text, p_status subscription_status, p_period_end timestamp with time zone, p_provider text DEFAULT 'manual'::text, p_provider_ref text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_plan     public.plans%rowtype;
  v_existant uuid;
  v_after    public.subscriptions%rowtype;
begin
  if not app.is_platform_admin() then
    raise exception 'Réservé à l’équipe Wousson'
      using errcode = '42501';
  end if;

  select * into v_plan from public.plans where code = p_plan_code;
  if not found then
    raise exception 'Plan inconnu : %', p_plan_code
      using errcode = '22023';
  end if;

  select id into v_existant
  from public.subscriptions
  where organization_id = p_organization_id;

  -- `cancelled_at` EST EXIGE PAR LA CONTRAINTE quand le statut est
  -- « resilie ». Une resiliation sans date ne dit pas depuis quand, et
  -- c'est precisement ce qu'on demande six mois plus tard.
  insert into public.subscriptions
    (organization_id, plan_id, status, current_period_start,
     current_period_end, cancelled_at, provider, provider_subscription_id)
  values
    (p_organization_id, v_plan.id, p_status, now(), p_period_end,
     case when p_status = 'cancelled' then now() end,
     p_provider, p_provider_ref)
  on conflict (organization_id) do update
    set plan_id = excluded.plan_id,
        status = excluded.status,
        -- La periode COURANTE ne se reecrit pas a chaque prolongation :
        -- sans cela, « client depuis » repartirait de zero a chaque
        -- reglement.
        current_period_start = coalesce(
          public.subscriptions.current_period_start,
          excluded.current_period_start),
        current_period_end = excluded.current_period_end,
        cancelled_at = excluded.cancelled_at,
        provider = excluded.provider,
        provider_subscription_id = coalesce(
          excluded.provider_subscription_id,
          public.subscriptions.provider_subscription_id),
        updated_at = now()
  returning * into v_after;

  -- LA TRACE SUIT LE CHANGEMENT, toujours. Un abonnement prolonge sans
  -- rien dans `subscription_events` ne se reconstitue pas six mois plus
  -- tard, quand un client conteste une suspension.
  insert into public.subscription_events
    (organization_id, subscription_id, event_type, provider, amount,
     currency, payload)
  values (
    p_organization_id,
    v_after.id,
    case when v_existant is null then 'created' else 'renewed' end,
    p_provider,
    v_plan.price_amount,
    v_plan.currency,
    jsonb_build_object(
      'plan', p_plan_code,
      'status', p_status,
      'provider_ref', p_provider_ref,
      'period_end', p_period_end
    )
  );

  return jsonb_build_object(
    'subscription_id', v_after.id,
    'status', v_after.status,
    'current_period_end', v_after.current_period_end
  );
end;
$function$;

-- public.start_subscription_checkout(p_plan_code text, p_provider text, p_organization_id uuid, p_billing_interval text)
CREATE OR REPLACE FUNCTION public.start_subscription_checkout(p_plan_code text, p_provider text, p_organization_id uuid DEFAULT NULL::uuid, p_billing_interval text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org       uuid;
  v_devise    public.currency_code;
  v_provider  public.payment_providers%rowtype;
  v_plan      public.plans%rowtype;
  v_prix      public.plan_prices%rowtype;
  v_ouvert    public.subscription_payments%rowtype;
  v_sub       public.subscriptions%rowtype;
  v_type      text;
  v_paiement  public.subscription_payments%rowtype;
  v_client    text;
  v_essai     timestamptz;
  v_periode   public.billing_interval;
begin
  if p_billing_interval is not null and p_billing_interval <> 'month' then
    raise exception 'Wousson ne propose que l’abonnement mensuel.'
      using errcode = '22023';
  end if;

  if p_organization_id is not null then
    v_org := p_organization_id;
  else
    select om.organization_id into v_org
    from public.organization_members om
    where om.user_id = (select auth.uid())
      and om.status = 'active'
      and om.role = 'farm_manager'
    limit 1;
  end if;

  if v_org is null
     or not app.has_org_role(v_org, array['farm_manager']::public.org_role[])
  then
    raise exception 'Réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_provider
  from public.payment_providers
  where code = p_provider and is_active and is_client_selectable;

  if not found then
    raise exception 'Moyen de paiement indisponible : %', p_provider
      using errcode = '22023';
  end if;

  select * into v_plan from public.plans where code = p_plan_code and is_active;
  if not found then
    raise exception 'Offre inconnue : %', p_plan_code
      using errcode = '22023';
  end if;

  v_periode := coalesce(p_billing_interval::public.billing_interval, v_plan.billing_interval);

  select * into v_sub
  from public.subscriptions
  where organization_id = v_org;

  -- Deux appareils qui appuient ensemble ne doivent pas ouvrir deux
  -- prélèvements.
  if v_sub.provider_subscription_id is not null
     and v_sub.provider = v_provider.code
     and v_sub.status in ('active', 'past_due')
  then
    raise exception
      'Un abonnement est déjà en cours. Gérez-le depuis « Gérer mon abonnement ».'
      using errcode = '22023';
  end if;

  -- La devise de l’organisation si le fournisseur la débite, sinon la
  -- première qu’il débite. Jamais reçue de l’appelant.
  select o.default_currency into v_devise
  from public.organizations o
  where o.id = v_org;

  select pp.* into v_prix
  from public.plan_prices pp
  where pp.plan_id = v_plan.id
    and pp.is_active
    and pp.billing_interval = v_periode
    and pp.currency = any (v_provider.currencies)
  order by pp.currency = v_devise desc,
           array_position(v_provider.currencies, pp.currency)
  limit 1;

  if not found then
    raise exception
      '% ne règle pas en %. Aucun tarif n’est publié dans une devise qu’il accepte.',
      v_provider.label, v_plan.currency
      using errcode = '22023';
  end if;

  update public.subscription_payments
  set status = 'expired', updated_at = now()
  where organization_id = v_org
    and status in ('pending', 'processing')
    and expires_at <= now();

  if v_sub.provider = v_provider.code then
    v_client := v_sub.provider_customer_id;
  end if;

  if v_sub.status = 'trialing' and v_sub.current_period_end > now() then
    v_essai := v_sub.current_period_end;
  end if;

  -- Une intention ouverte se reprend.
  select * into v_ouvert
  from public.subscription_payments
  where organization_id = v_org
    and provider = v_provider.code
    and plan_id = v_plan.id
    and currency = v_prix.currency
    and billing_interval = v_prix.billing_interval
    and status in ('pending', 'processing')
    and expires_at > now()
  order by created_at desc
  limit 1;

  if found then
    v_paiement := v_ouvert;
  else
    v_type := case
      when v_sub.id is null then 'subscription_initial'
      else 'subscription_renewal'
    end;

    insert into public.subscription_payments
      (organization_id, subscription_id, plan_id, provider, reference,
       payment_type, status, amount, currency, billing_interval,
       expires_at, created_by, metadata)
    values
      (v_org, v_sub.id, v_plan.id, v_provider.code, app.new_payment_reference(),
       v_type, 'pending', v_prix.amount, v_prix.currency, v_prix.billing_interval,
       now() + v_provider.checkout_ttl, (select auth.uid()),
       jsonb_build_object('plan_code', v_plan.code))
    returning * into v_paiement;
  end if;

  return jsonb_build_object(
    'payment_id',           v_paiement.id,
    'organization_id',      v_paiement.organization_id,
    'reference',            v_paiement.reference,
    'provider',             v_paiement.provider,
    'amount',               v_paiement.amount,
    'currency',             v_paiement.currency,
    'billing_interval',     v_paiement.billing_interval,
    'plan_code',            v_plan.code,
    'checkout_url',         v_paiement.checkout_url,
    'provider_payment_id',  v_paiement.provider_payment_id,
    'hosted_checkout',      v_provider.hosted_checkout,
    'idempotency_key',      v_paiement.idempotency_key,
    'expires_at',           v_paiement.expires_at,
    'plan_name',            v_plan.name,
    'provider_customer_id', v_client,
    'trial_end',            v_essai,
    'reused',               v_ouvert.id is not null
  );
end;
$function$;

-- public.sync_provider_subscription(p_provider text, p_provider_event_id text, p_provider_subscription_id text, p_status text, p_reference text, p_provider_customer_id text, p_cancel_at_period_end boolean, p_cancelled_at timestamp with time zone, p_plan_code text, p_payload jsonb)
CREATE OR REPLACE FUNCTION public.sync_provider_subscription(p_provider text, p_provider_event_id text, p_provider_subscription_id text, p_status text, p_reference text DEFAULT NULL::text, p_provider_customer_id text DEFAULT NULL::text, p_cancel_at_period_end boolean DEFAULT false, p_cancelled_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_plan_code text DEFAULT NULL::text, p_payload jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_sub      public.subscriptions%rowtype;
  v_paiement public.subscription_payments%rowtype;
  v_plan     uuid;
  v_statut   public.subscription_status;
  v_evenement_id text := p_provider_event_id;
  v_traces   text[] := array[]::text[];
  v_trace    text;
  v_lie      boolean := false;
begin
  if p_status not in ('trialing', 'active', 'past_due', 'cancelled') then
    raise exception 'Statut d’abonnement inattendu : %', p_status
      using errcode = '22023';
  end if;

  if p_provider_event_id is not null and exists (
    select 1 from public.subscription_events
    where provider = p_provider and provider_event_id = p_provider_event_id
  ) then
    return jsonb_build_object('applied', false, 'reason', 'already_applied');
  end if;

  select * into v_sub
  from public.subscriptions
  where provider = p_provider
    and provider_subscription_id = p_provider_subscription_id
  for update;

  if not found then
    -- L'ESSAI EST A WOUSSON (ADR-023). Un abonnement que le fournisseur dit
    -- en essai n'a rien encaissé : il ne se relie pas, n'annule aucune
    -- intention et ne touche aucune période.
    if p_status = 'trialing' then
      return jsonb_build_object('applied', false, 'reason', 'provider_trial_ignored');
    end if;

    if p_reference is null then
      return jsonb_build_object('applied', false, 'reason', 'unknown_subscription');
    end if;

    select * into v_paiement
    from public.subscription_payments
    where reference = p_reference;

    if not found then
      return jsonb_build_object('applied', false, 'reason', 'unknown_reference');
    end if;

    if v_paiement.provider <> p_provider then
      return jsonb_build_object('applied', false, 'reason', 'provider_mismatch');
    end if;

    select * into v_sub
    from public.subscriptions
    where organization_id = v_paiement.organization_id
    for update;

    if not found then
      return jsonb_build_object('applied', false, 'reason', 'no_subscription');
    end if;

    -- Un autre abonnement du même fournisseur court déjà : c'est un
    -- événement d'un abonnement remplacé, ou un double prélèvement que
    -- l'équipe doit voir. On ne relie pas.
    if v_sub.provider_subscription_id is not null
       and v_sub.provider = p_provider
       and v_sub.status in ('active', 'past_due')
    then
      return jsonb_build_object('applied', false, 'reason', 'other_subscription_active');
    end if;

    update public.subscriptions
    set provider = p_provider,
        provider_subscription_id = p_provider_subscription_id,
        updated_at = now()
    where id = v_sub.id
    returning * into v_sub;

    v_lie := true;
  end if;

  v_statut := case
    -- Rien n'est encaissé tant que le règlement n'est pas passé : un
    -- abonnement qu'on vient de relier garde son statut jusque-là, la
    -- période étant celle de l'ancien essai. Un `trialing` du fournisseur
    -- ne change jamais le statut.
    when p_status = 'trialing' then v_sub.status
    when v_lie and p_status = 'active' then v_sub.status
    else p_status::public.subscription_status
  end;

  if p_plan_code is not null then
    select id into v_plan from public.plans where code = p_plan_code;
  end if;

  if v_statut <> v_sub.status and v_statut in ('past_due', 'cancelled') then
    v_traces := v_traces || v_statut::text;
  end if;
  if v_plan is not null and v_plan <> v_sub.plan_id then
    v_traces := v_traces || 'plan_changed'::text;
  end if;

  update public.subscriptions
  set status = v_statut,
      cancel_at_period_end = coalesce(p_cancel_at_period_end, false),
      cancelled_at = case
        when v_statut = 'cancelled'
          then coalesce(cancelled_at, p_cancelled_at, now())
        else null
      end,
      provider_customer_id = coalesce(p_provider_customer_id, provider_customer_id),
      plan_id = coalesce(v_plan, plan_id),
      updated_at = now()
  where id = v_sub.id;

  foreach v_trace in array v_traces loop
    insert into public.subscription_events
      (organization_id, subscription_id, event_type, provider,
       provider_event_id, payload)
    values
      (v_sub.organization_id, v_sub.id, v_trace, p_provider,
       v_evenement_id, p_payload || jsonb_build_object('status', p_status));
    v_evenement_id := null;
  end loop;

  return jsonb_build_object(
    'applied',         true,
    'organization_id', v_sub.organization_id,
    'status',          v_statut,
    'changes',         to_jsonb(v_traces)
  );
end;
$function$;

-- public.update_legal_identity(p_legal_name text, p_legal_form text, p_tax_id text, p_trade_register text, p_tax_regime text, p_address text, p_phone text, p_contact_email text)
CREATE OR REPLACE FUNCTION public.update_legal_identity(p_legal_name text, p_legal_form text, p_tax_id text, p_trade_register text, p_tax_regime text, p_address text, p_phone text, p_contact_email text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user  uuid := (select auth.uid());
  v_org   uuid;
  v_email text := nullif(btrim(coalesce(p_contact_email, '')), '');
  v_phone text := nullif(btrim(coalesce(p_phone, '')), '');
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  select om.organization_id into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'Seul le responsable tient la fiche de l’entreprise'
      using errcode = '42501';
  end if;

  if length(btrim(coalesce(p_legal_name, ''))) > 200
     or length(btrim(coalesce(p_legal_form, ''))) > 60
     or length(btrim(coalesce(p_tax_id, ''))) > 40
     or length(btrim(coalesce(p_trade_register, ''))) > 60
     or length(btrim(coalesce(p_tax_regime, ''))) > 60
     or length(btrim(coalesce(p_address, ''))) > 300 then
    raise exception 'Une mention dépasse la longueur permise' using errcode = '22023';
  end if;

  if v_phone is not null and length(v_phone) not between 4 and 32 then
    raise exception 'Ce numéro de téléphone n’est pas valide' using errcode = '22023';
  end if;

  if v_email is not null
     and v_email !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$' then
    raise exception 'Cette adresse électronique n’est pas valide' using errcode = '22023';
  end if;

  -- Un champ vidé redevient « Xxxxx » sur la pièce suivante : c'est voulu,
  -- la pièce dit ce qui manque plutôt que d'inventer.
  update public.organizations o
     set legal_name     = nullif(btrim(coalesce(p_legal_name, '')), ''),
         legal_form     = nullif(btrim(coalesce(p_legal_form, '')), ''),
         tax_id         = nullif(btrim(coalesce(p_tax_id, '')), ''),
         trade_register = nullif(btrim(coalesce(p_trade_register, '')), ''),
         tax_regime     = nullif(btrim(coalesce(p_tax_regime, '')), ''),
         address        = nullif(btrim(coalesce(p_address, '')), ''),
         phone          = v_phone,
         contact_email  = v_email,
         updated_by     = v_user
   where o.id = v_org;

  return jsonb_build_object('organization_id', v_org);
end;
$function$;
