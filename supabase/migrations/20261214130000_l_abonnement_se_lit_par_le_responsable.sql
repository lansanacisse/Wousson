-- L'abonnement se lit par le responsable (#63, ADR-064)
--
-- Tout membre lisait la ligne `subscriptions` : offre, dates, identifiants du
-- fournisseur. Un gestionnaire n'a besoin que d'une réponse : la saisie
-- est-elle ouverte ? `entry_locked` la donne, et rien d'autre.

alter policy subscriptions_select on public.subscriptions
  using (
    app.has_org_role(organization_id, array['farm_manager']::public.org_role[])
    or app.is_platform_admin()
  );

create function public.entry_locked()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(bool_or(app.organization_write_locked(om.organization_id)), false)
  from public.organization_members om
  where om.user_id = (select auth.uid())
    and om.status = 'active';
$fn$;

comment on function public.entry_locked() is
  'Vrai si la saisie est suspendue pour l''organisation de l''appelant. '
  'Ne dit ni l''offre, ni les dates, ni la raison.';

revoke all on function public.entry_locked() from public, anon;
grant execute on function public.entry_locked() to authenticated;
