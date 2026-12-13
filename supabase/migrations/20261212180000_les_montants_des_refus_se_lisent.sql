-- Les montants des refus se lisent comme dans l'application.
--
-- Recette du 12 décembre 2026 : un second règlement trop gros renvoyait
-- « Ce règlement porterait le total encaissé à 80.00 pour une vente de
-- 40.00 ». Le message s'affiche tel quel : point décimal, aucune devise.
--
-- `app.format_amount` écrit « 1 350 000 GNF », « 80,00 EUR » : espace fine
-- entre les milliers comme `app.french_number`, deux décimales en euros et
-- en dollars, aucune en francs. Les phrases des refus ne changent pas :
-- `server_messages.dart` les reconnaît à leur texte.

create or replace function app.format_amount(p_amount numeric, p_currency text)
returns text
language sql
immutable
set search_path = ''
as $fn$
  with d as (
    select case when upper(p_currency) in ('EUR', 'USD') then 2 else 0 end as n
  ),
  r as (
    select abs(round(p_amount, d.n)) as v, round(p_amount, d.n) < 0 as negatif, d.n
    from d
  )
  select case when r.negatif then '-' else '' end
    || regexp_replace(trunc(r.v)::text, '(\d)(?=(\d{3})+$)', '\1' || chr(8239), 'g')
    || case when r.n > 0
         then ',' || lpad(((r.v - trunc(r.v)) * 10::numeric ^ r.n)::bigint::text, r.n, '0')
         else '' end
    || coalesce(chr(160) || nullif(trim(p_currency), ''), '')
  from r;
$fn$;

comment on function app.format_amount(numeric, text) is
  'Montant lisible en français, suivi de sa devise : « 1 350 000 GNF », '
  '« 80,00 EUR ». Deux décimales en EUR et USD, aucune ailleurs.';

revoke all on function app.format_amount(numeric, text) from public, anon, authenticated;


-- app.guard_sale_covers_payments (dernière version : 20261212174000_les_refus_commencent_par_une_majuscule.sql)
create or replace function app.guard_sale_covers_payments()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_regle numeric(16, 2);
begin
  select coalesce(sum(p.amount), 0)
    into v_regle
  from public.payments p
  where p.sale_id = new.id
    and p.status = 'confirmed';

  if v_regle = 0 then
    return null;
  end if;

  if new.status <> 'confirmed' then
    raise exception
      'Cette vente porte % déjà encaissé : contre-passer les règlements '
      'avant de la sortir des comptes',
      app.format_amount(v_regle, new.currency)
      using errcode = '23514';
  end if;

  if new.total_amount < v_regle then
    raise exception
      'Cette vente tomberait à % alors que % a déjà été encaissé',
      app.format_amount(new.total_amount, new.currency),
      app.format_amount(v_regle, new.currency)
      using errcode = '23514',
            hint = 'contre-passer un règlement avant de baisser le montant';
  end if;

  return null;
end;
$function$
;

-- app.guard_payment_within_sale_total (dernière version : 20261212174000_les_refus_commencent_par_une_majuscule.sql)
create or replace function app.guard_payment_within_sale_total()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_total numeric(16, 2);
  v_devise text;
  v_autres numeric(16, 2);
begin
  -- Brouillon, annulé, contre-passé : `sale_balances` les ignore, cette
  -- règle aussi. Le passage de `draft` à `confirmed` repasse ici.
  if new.status <> 'confirmed' then
    return new;
  end if;

  select s.total_amount, s.currency
    into v_total, v_devise
  from public.sales s
  where s.id = new.sale_id
  for no key update;

  -- Vente absente : la clé étrangère `payments_sale_fkey` tranchera.
  if v_total is null then
    return new;
  end if;

  -- Sur une modification, la ligne réécrite ne se compte pas deux fois.
  select coalesce(sum(p.amount), 0)
    into v_autres
  from public.payments p
  where p.sale_id = new.sale_id
    and p.status = 'confirmed'
    and p.id <> new.id;

  if v_autres + new.amount > v_total then
    raise exception
      'Ce règlement porterait le total encaissé à % pour une vente de %',
      app.format_amount(v_autres + new.amount, v_devise),
      app.format_amount(v_total, v_devise)
      using errcode = '23514',
            hint = 'saisir au plus le solde restant, ou contre-passer un '
                   'règlement précédent';
  end if;

  return new;
end;
$function$
;
