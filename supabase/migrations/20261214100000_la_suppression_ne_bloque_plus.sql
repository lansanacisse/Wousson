-- La suppression d'une organisation aboutit toujours (ADR-039)
--
-- Deux défauts trouvés en supprimant les organisations de test (2026-12-12).
--
-- 1. Une organisation échue ne pouvait pas être supprimée : la cascade met à
--    jour des lignes (contacts retirés des ventes…) et le verrou de saisie
--    refusait. `delete_organization` lève le verrou pour elle seule.
-- 2. Un compte qui avait accepté une invitation ailleurs ne pouvait pas être
--    effacé. L'invitation garde sa trace (acceptée, datée) ; le lien vers le
--    compte disparu tombe. Un compte retenu par d'autres traces est gardé au
--    lieu de faire échouer toute la suppression.
--
-- Les deux fonctions repartent de 20261212195000, dont elles gardent les
-- messages.

CREATE OR REPLACE FUNCTION app.require_active_subscription()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_org uuid := coalesce(new.organization_id, old.organization_id);
begin
  -- PAS DE CONTOURNEMENT POUR LA PLATEFORME (ADR-004), sauf pendant que
  -- `delete_organization` efface cette organisation-ci.
  if coalesce(current_setting('wousson.deleting_organization', true), '') = v_org::text then
    return new;
  end if;

  if app.organization_write_locked(v_org) then
    raise exception
      'Abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  return new;
end;
$function$;


alter table public.invitations
  drop constraint invitations_accepted_consistency,
  add constraint invitations_accepted_consistency
    check (
      (status = 'accepted' and accepted_at is not null)
      or (status <> 'accepted' and accepted_at is null and accepted_by is null)
    );

alter table public.invitations
  drop constraint invitations_accepted_by_fkey,
  add constraint invitations_accepted_by_fkey
    foreign key (accepted_by) references auth.users (id) on delete set null;

alter table public.invitations
  drop constraint invitations_created_by_fkey,
  add constraint invitations_created_by_fkey
    foreign key (created_by) references auth.users (id) on delete set null;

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
  v_accounts_kept    integer := 0;
  v_account          uuid;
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

  -- Le verrou de saisie refuserait les mises à jour en cascade d'une
  -- organisation échue : levé pour elle seule, dans cette transaction.
  perform set_config('wousson.deleting_organization', p_organization_id::text, true);

  for v_farm in
    select id from public.farms where organization_id = p_organization_id
  loop
    perform app.purge_farm_contents(v_farm.id);
  end loop;

  delete from public.organizations where id = p_organization_id;

  perform set_config('wousson.deleting_organization', '', true);

  -- Un compte qui a laissé des saisies ailleurs ne peut pas s'effacer : il
  -- est gardé, et la suppression de l'organisation aboutit quand même.
  if v_requested then
    for v_account in
      select u.id from auth.users u
       where u.id = any (v_accounts)
         and not exists (
           select 1 from app.platform_admins pa where pa.user_id = u.id
         )
         and not exists (
           select 1 from public.organization_members om where om.user_id = u.id
         )
    loop
      begin
        delete from auth.users where id = v_account;
        v_accounts_deleted := v_accounts_deleted + 1;
      exception when foreign_key_violation then
        v_accounts_kept := v_accounts_kept + 1;
      end;
    end loop;
  end if;

  return jsonb_build_object(
    'organization_id', v_org.id,
    'organization_name', v_org.name,
    'farms_deleted', v_farms,
    'members_removed', v_members,
    'accounts_deleted', v_accounts_deleted,
    'accounts_kept', v_accounts_kept
  );
end;
$function$;
