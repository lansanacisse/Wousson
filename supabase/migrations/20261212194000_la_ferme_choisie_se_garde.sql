-- La ferme choisie se garde dans le compte (ADR-060)
--
-- Une ligne par membre et par organisation : la dernière ferme choisie.
-- Écrite par `set_selected_farm`, lue par RLS. La lecture ne rend la ligne
-- que si la ferme est encore accessible : une ferme supprimée emporte la
-- ligne, une ferme devenue inaccessible la cache, et l'application retombe
-- sur sa ferme par défaut.

create table public.farm_selections (
  user_id         uuid not null references auth.users (id) on delete cascade,
  organization_id uuid not null
    references public.organizations (id) on delete cascade,
  farm_id         uuid not null,
  updated_at      timestamptz not null default now(),

  primary key (user_id, organization_id),

  constraint farm_selections_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete cascade
);

create index farm_selections_farm_idx on public.farm_selections (farm_id);

comment on table public.farm_selections is
  'Dernière ferme choisie par un membre dans son organisation (ADR-060). '
  'Une ligne absente ou invisible vaut la ferme par défaut.';

alter table public.farm_selections enable row level security;
alter table public.farm_selections force row level security;

create policy farm_selections_select_own
  on public.farm_selections
  for select
  to authenticated
  using (
    user_id = (select auth.uid())
    and app.has_farm_access(farm_id)
  );

grant select on public.farm_selections to authenticated;
revoke insert, update, delete on public.farm_selections from authenticated;


create or replace function public.set_selected_farm(p_farm_id uuid)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
begin
  if v_user is null then
    raise exception 'Authentification requise' using errcode = '42501';
  end if;

  -- Inexistante ou hors de portée : la même réponse.
  select f.organization_id into v_org
  from public.farms f
  where f.id = p_farm_id;

  if v_org is null or app.has_farm_access(p_farm_id) is not true then
    raise exception 'Ferme hors de votre périmètre' using errcode = '42501';
  end if;

  insert into public.farm_selections (user_id, organization_id, farm_id)
  values (v_user, v_org, p_farm_id)
  on conflict (user_id, organization_id) do update
    set farm_id    = excluded.farm_id,
        updated_at = now();
end;
$fn$;

comment on function public.set_selected_farm(uuid) is
  'Enregistre la ferme choisie par l''appelant dans son organisation '
  '(ADR-060). Idempotente : le dernier choix l''emporte.';

revoke all on function public.set_selected_farm(uuid) from public, anon;
grant execute on function public.set_selected_farm(uuid) to authenticated;
