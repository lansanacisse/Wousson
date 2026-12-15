-- =====================================================================
-- Les chiffres se demandent par WhatsApp (ADR-065)
--
-- Une ligne par ferme visible : ce que le robot répond à « combien d'œufs
-- cette semaine ? ». SECURITY INVOKER : appelée au nom du membre, elle ne
-- voit que les fermes que la RLS lui ouvre. Aucun paramètre ne désigne une
-- organisation ni une ferme : elles viennent de la session, jamais du
-- message.
--
-- Le taux de ponte se calcule ensuite avec la formule de l'application
-- (`production_by_period`) : œufs ÷ pondeuses-jours des jours de collecte.
-- =====================================================================

create function public.whatsapp_figures(p_from date, p_to date)
returns table (
  farm_id         uuid,
  farm_name       text,
  eggs            bigint,
  broken          bigint,
  collection_days integer,
  layer_days      bigint,
  layer_deaths    bigint,
  layer_cullings  bigint,
  layers_at_end   integer,
  has_layers      boolean
)
language sql
stable
security invoker
set search_path = ''
as $fn$
  select
    f.id,
    f.name,
    coalesce(c.eggs, 0)::bigint,
    coalesce(c.broken, 0)::bigint,
    coalesce(c.days, 0)::integer,
    coalesce(c.layer_days, 0)::bigint,
    coalesce(e.deaths, 0)::bigint,
    coalesce(e.cullings, 0)::bigint,
    public.farm_population_at(f.id, p_to, 'layer'),
    exists (
      select 1 from public.livestock_events x
       where x.farm_id = f.id
         and x.category = 'layer'
         and x.cancelled_at is null
         and x.occurred_on <= p_to
    )
  from public.farms f
  left join lateral (
    select sum(ec.total_eggs) as eggs,
           sum(ec.broken) as broken,
           count(*) as days,
           sum(public.layers_counted_on(f.id, ec.collection_date)) as layer_days
      from public.egg_collections ec
     where ec.farm_id = f.id
       and ec.collection_date between p_from and p_to
  ) c on true
  left join lateral (
    select sum(le.quantity) filter (where le.event_type = 'mortality') as deaths,
           sum(le.quantity) filter (where le.event_type = 'culling') as cullings
      from public.livestock_events le
     where le.farm_id = f.id
       and le.category = 'layer'
       and le.cancelled_at is null
       and le.occurred_on between p_from and p_to
  ) e on true
  where f.is_active
    and p_from <= p_to
  order by f.name;
$fn$;

comment on function public.whatsapp_figures(date, date) is
  'Chiffres d''une période par ferme visible, pour les questions WhatsApp '
  '(ADR-065). Security invoker : la RLS choisit les fermes.';

-- Ni anon, ni service_role : ce dernier passe outre la RLS et verrait toutes
-- les organisations. Seul l'appel au nom du membre a un sens.
revoke all on function public.whatsapp_figures(date, date) from public, anon, service_role;
grant execute on function public.whatsapp_figures(date, date) to authenticated;
