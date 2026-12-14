-- Une vente rétablie nomme son client (ADR-049, ADR-059)
--
-- Recette du 13 décembre 2026 : une vente comptant sans fiche client,
-- annulée puis rétablie, revenait sans ses règlements. Elle devenait une
-- créance « Client non renseigné », que personne ne peut relancer, alors que
-- `record_sale` refuse d'en créer une.
--
-- Un déclencheur, et non un contrôle dans `restore_sale` : la policy
-- `sales_update` laisse aussi passer un `PATCH` du statut.
--
-- `after` : `total_amount` est une colonne générée, calculée après les
-- déclencheurs `before`.

create or replace function app.guard_restored_sale_customer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_regle numeric(16, 2);
begin
  select coalesce(sum(p.amount), 0)
    into v_regle
  from public.payments p
  where p.sale_id = new.id
    and p.status = 'confirmed';

  if new.total_amount > v_regle then
    raise exception 'Une vente à crédit nomme son client : choisissez ou créez sa fiche'
      using errcode = '23514';
  end if;

  return null;
end;
$fn$;

comment on function app.guard_restored_sale_customer() is
  'Refuse de rétablir une vente annulée qui resterait due sans fiche client '
  '(ADR-049, ADR-059).';

revoke all on function app.guard_restored_sale_customer()
  from public, anon, authenticated;

create trigger sales_restored_names_customer
  after update of status on public.sales
  for each row
  when (old.status = 'cancelled' and new.status = 'confirmed'
        and new.contact_id is null)
  execute function app.guard_restored_sale_customer();
