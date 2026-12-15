-- L'accès à la ferme se lit une fois par requête, plus une fois par ligne
--
-- `app.has_farm_access(farm_id)` est `security definer` : PostgreSQL ne
-- l'intègre pas au plan, et relance la requête de
-- `app.current_user_farm_ids()` pour chaque ligne lue. Sur 25 mouvements de
-- stock, Marges dépassait le délai de 8 s : les fonctions de coût relisent
-- les mouvements pour chaque sortie d'aliment.
--
-- `farm_id = any ((select app.current_user_farm_ids())::uuid[])` dit la même
-- chose, nul compris, mais la sous-requête sans corrélation devient un
-- InitPlan, évalué une fois. Chaque policy est reprise telle que la base la
-- décrit ; seul l'appel change.

grant execute on function app.current_user_farm_ids() to authenticated;

set local lock_timeout = '5s';

do $do$
declare
  p record;
  v_motif constant text := 'app\.has_farm_access\(([a-z_.]+)\)';
  v_forme constant text :=
    '(\1 = ANY ((SELECT app.current_user_farm_ids())::uuid[]))';
  v_using text;
  v_check text;
  v_sql text;
begin
  for p in
    select n.nspname, c.relname, pol.polname,
           pg_get_expr(pol.polqual, pol.polrelid) as qual,
           pg_get_expr(pol.polwithcheck, pol.polrelid) as withcheck
    from pg_policy pol
    join pg_class c on c.oid = pol.polrelid
    join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public'
      and (pg_get_expr(pol.polqual, pol.polrelid) like '%app.has_farm_access(%'
        or pg_get_expr(pol.polwithcheck, pol.polrelid) like '%app.has_farm_access(%')
  loop
    v_using := regexp_replace(p.qual, v_motif, v_forme, 'g');
    v_check := regexp_replace(p.withcheck, v_motif, v_forme, 'g');
    v_sql := format('alter policy %I on %I.%I', p.polname, p.nspname, p.relname);
    if v_using is not null then
      v_sql := v_sql || format(' using (%s)', v_using);
    end if;
    if v_check is not null then
      v_sql := v_sql || format(' with check (%s)', v_check);
    end if;
    execute v_sql;
  end loop;

  if exists (
    select 1 from pg_policy pol
    where pg_get_expr(pol.polqual, pol.polrelid) like '%has_farm_access(%'
       or pg_get_expr(pol.polwithcheck, pol.polrelid) like '%has_farm_access(%'
  ) then
    raise exception 'Une policy appelle encore has_farm_access ligne par ligne';
  end if;
end;
$do$;
