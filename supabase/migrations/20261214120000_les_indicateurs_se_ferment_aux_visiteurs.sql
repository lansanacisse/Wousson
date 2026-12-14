-- Les indicateurs ne s'appellent plus sans compte (#65, #67, #72 à #76)
--
-- PostgreSQL donne `execute` à PUBLIC à la création d'une fonction, et ces
-- sept-là l'avaient gardé. La RLS ne rendait aucune ligne à un visiteur, mais
-- il pouvait les appeler.

revoke all on function public.finance_by_period(uuid, public.period_grain, date, date)
  from public, anon;
grant execute on function public.finance_by_period(uuid, public.period_grain, date, date)
  to authenticated;

revoke all on function public.production_cost_by_period(uuid, public.period_grain, date, date)
  from public, anon;
grant execute on function public.production_cost_by_period(uuid, public.period_grain, date, date)
  to authenticated;

revoke all on function public.production_by_period(uuid, public.period_grain, date, date)
  from public, anon;
grant execute on function public.production_by_period(uuid, public.period_grain, date, date)
  to authenticated;

revoke all on function public.livestock_by_period(uuid, public.period_grain, date, date, public.livestock_category)
  from public, anon;
grant execute on function public.livestock_by_period(uuid, public.period_grain, date, date, public.livestock_category)
  to authenticated;

revoke all on function public.feed_by_period(uuid, public.period_grain, date, date, public.livestock_category)
  from public, anon;
grant execute on function public.feed_by_period(uuid, public.period_grain, date, date, public.livestock_category)
  to authenticated;

revoke all on function public.farm_population_at(uuid, date, public.livestock_category)
  from public, anon;
grant execute on function public.farm_population_at(uuid, date, public.livestock_category)
  to authenticated;

revoke all on function public.layers_counted_on(uuid, date)
  from public, anon;
grant execute on function public.layers_counted_on(uuid, date)
  to authenticated;
