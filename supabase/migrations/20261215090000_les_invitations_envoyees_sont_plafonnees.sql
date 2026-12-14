-- Dix invitations envoyées par heure et par compte, au plus (#64)
--
-- `invite-user` envoie un courriel à chaque invitation : c'est elle qui
-- appelle cette fonction, pas `create_invitation`, qui n'envoie rien. Le
-- verrou sérialise les appels d'un même compte, pour que deux requêtes
-- simultanées ne comptent pas toutes deux sous le plafond.

create or replace function public.create_invitation_rate_limited(
  p_email text,
  p_role public.org_role,
  p_farm_id uuid default null,
  p_valid_for interval default '7 days',
  p_organization_id uuid default null,
  p_duties public.member_duty[] default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user_id uuid := (select auth.uid());
begin
  if v_user_id is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  perform pg_advisory_xact_lock(
    hashtextextended('invitation:' || v_user_id::text, 0)
  );

  if (
    select count(*) from public.invitations i
    where i.created_by = v_user_id
      and i.created_at > now() - interval '1 hour'
  ) >= 10 then
    raise exception 'Trop d’invitations en une heure. Réessayez plus tard.'
      using errcode = '53400';
  end if;

  return public.create_invitation(
    p_email, p_role, p_farm_id, p_valid_for, p_organization_id, p_duties
  );
end;
$function$;

revoke all on function public.create_invitation_rate_limited(
  text, public.org_role, uuid, interval, uuid, public.member_duty[]
) from public, anon;
grant execute on function public.create_invitation_rate_limited(
  text, public.org_role, uuid, interval, uuid, public.member_duty[]
) to authenticated;
