// Seconde passe de recette du 12 decembre 2026, cote base.
//
// Un groupe par sujet, chacun dans sa ferme creee ici et annulee a la fin :
// reglement sur vente annulee, ration qui suit la date de la collecte,
// retablir par une fonction, introuvable sans rien reveler, refus en
// majuscule, ferme choisie gardee dans le compte (ADR-060).

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const FERME_REGLEMENT = 'a0000000-0000-4000-8000-000000fec201';
const FERME_RATION = 'a0000000-0000-4000-8000-000000fec202';
const FERME_RETABLIR = 'a0000000-0000-4000-8000-000000fec203';
const FERME_CHOIX = 'a0000000-0000-4000-8000-000000fec204';
const FERME_VIDE = 'a0000000-0000-4000-8000-000000fec205';
const INCONNU = 'a0000000-0000-4000-8000-0000000fffff';

async function tenter(client, sql, params = []) {
  await client.query('savepoint recette2_try');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint recette2_try');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint recette2_try');
    await client.query('release savepoint recette2_try');
    return { ok: false, rows: [], code: error.code, message: error.message };
  }
}

const one = async (client, sql, params = []) =>
  (await client.query(sql, params)).rows[0];

export async function run(client) {
  await client.query('savepoint retours_recette_2');
  try {
    await parcours(client);
  } finally {
    await client.query('rollback to savepoint retours_recette_2');
    await client.query('release savepoint retours_recette_2');
  }
}

async function parcours(client) {
  const { j } = await one(client,
    `select (now() at time zone o.timezone)::date::text as j
       from public.organizations o where o.id = $1`, [ids.orgA]);
  const jour = (decalage) => `date '${j}' - ${decalage}`;

  for (const [ferme, nom] of [[FERME_REGLEMENT, 'Recette 2 reglement'],
                              [FERME_RATION, 'Recette 2 ration'],
                              [FERME_RETABLIR, 'Recette 2 retablir'],
                              [FERME_CHOIX, 'Recette 2 choix']]) {
    await client.query(
      `insert into public.farms (id, organization_id, name) values ($1, $2, $3)`,
      [ferme, ids.orgA, nom]);
    await client.query(
      `insert into public.farm_members (organization_id, farm_id, user_id)
       values ($1, $2, $3)`, [ids.orgA, ferme, ids.aOperator]);
    await client.query(
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity,
          occurred_on, is_initial, operation_id)
       values ($1, $2, 'layer', 'arrival', 100, ${jour(10)}, true, gen_random_uuid())`,
      [ids.orgA, ferme]);
  }

  const client2 = (await one(client,
    `insert into public.contacts (organization_id, name, operation_id)
     values ($1, 'Client recette 2', gen_random_uuid()) returning id`, [ids.orgA])).id;
  const vendre = async (ferme) => {
    const r = await asUser(client, ids.aOperator, () => tenter(client,
      `select public.record_sale(
         p_farm_id => $1, p_sale_type => 'other', p_quantity => 1,
         p_unit => 'sac', p_unit_price => 10000, p_occurred_on => ${jour(1)},
         p_operation_id => gen_random_uuid(), p_contact_id => $2) as r`,
      [ferme, client2]));
    check('une vente se cree', r.ok, r.message ?? '');
    return r;
  };
  const statut = async (table, id) => (await one(client,
    `select status::text as s from public.${table} where id = $1`, [id]))?.s;

  await reglementSurVenteAnnulee(client, vendre);
  await rationSuitLaDate(client, jour);
  await retablir(client, vendre, statut, jour);
  await introuvable(client, vendre);
  await refusEnMajuscule(client);
  await fermeChoisie(client);
}

// =====================================================================
async function reglementSurVenteAnnulee(client, vendre) {
  group('Recette 2 : une vente annulee ne recoit plus de reglement (ADR-059)');

  const annulee = (await vendre(FERME_REGLEMENT)).rows[0]?.r.sale_id;
  const vivante = (await vendre(FERME_REGLEMENT)).rows[0]?.r.sale_id;
  const annulation = await asUser(client, ids.aOperator, () => tenter(client,
    `select public.cancel_sale($1)`, [annulee]));
  check('la vente s annule', annulation.ok, annulation.message ?? '');

  const regler = (vente) => asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.payments
       (organization_id, sale_id, amount, currency, method, paid_on, operation_id)
     values ($1, $2, 5000, 'GNF', 'cash', current_date, gen_random_uuid())
     returning id`, [ids.orgA, vente]));

  const refus = await regler(annulee);
  expectEqual('un reglement sur la vente annulee est refuse', refus.code, '23514');
  check('et le dit avec une majuscule',
    /^Cette vente est annulée : elle ne reçoit plus de règlement$/.test(refus.message ?? ''),
    refus.message ?? '');
  expectEqual('aucun reglement ne s est pose', Number((await one(client,
    `select count(*)::int as n from public.payments where sale_id = $1`, [annulee])).n), 0);

  const accepte = await regler(vivante);
  check('un reglement sur une vente vivante passe', accepte.ok, accepte.message ?? '');

  const deplace = await asUser(client, ids.aOperator, () => tenter(client,
    `update public.payments set sale_id = $2 where id = $1`,
    [accepte.rows[0]?.id, annulee]));
  expectEqual('le deplacer vers la vente annulee est refuse', deplace.code, '23514');

  const bascule = await asUser(client, ids.aOperator, () => tenter(client,
    `select public.cancel_sale($1)`, [vivante]));
  check('annuler la vente vivante annule son reglement', bascule.ok, bascule.message ?? '');
  const ranime = await asUser(client, ids.aOperator, () => tenter(client,
    `update public.payments set status = 'confirmed' where id = $1`,
    [accepte.rows[0]?.id]));
  expectEqual('ranimer ce reglement est refuse', ranime.code, '23514');
}

// =====================================================================
async function rationSuitLaDate(client, jour) {
  group('Recette 2 : la ration suit la date de la collecte (ADR-047)');

  const item = (await one(client,
    `insert into public.inventory_items
       (organization_id, farm_id, name, category, unit, livestock_category,
        daily_ration_per_hen)
     values ($1, $2, 'Aliment recette 2', 'feed', 'kg', 'layer', 0.1) returning id`,
    [ids.orgA, FERME_RATION])).id;
  await client.query(
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, unit_cost, currency, is_opening, operation_id)
     values ($1, $2, $3, 'adjustment_in', 15, ${jour(8)}, 500, 'GNF', true,
             gen_random_uuid())`, [ids.orgA, FERME_RATION, item]);

  const actives = async (decalage) => (await client.query(
    `select id, quantity::numeric as q, app.movement_net_effect(id)::numeric as net
       from public.inventory_movements
      where item_id = $1 and source = 'auto_feed_ratio'
        and occurred_on = ${jour(decalage)}`, [item])).rows
    .filter((r) => Number(r.net) > 0);
  const stock = async () => Number((await one(client,
    `select coalesce(sum(case when movement_type in ('purchase', 'adjustment_in', 'transfer_in')
                              then quantity else -quantity end), 0)::numeric as s
       from public.inventory_movements where item_id = $1`, [item])).s);
  const deplacer = (collecte, decalage) => asUser(client, ids.aOperator, () => tenter(client,
    `update public.egg_collections set collection_date = ${jour(decalage)} where id = $1`,
    [collecte]));

  const collecte = await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units, operation_id)
     values ($1, $2, ${jour(5)}, 3, 0, gen_random_uuid()) returning id`,
    [ids.orgA, FERME_RATION]));
  check('la collecte du jour J-5 passe', collecte.ok, collecte.message ?? '');
  const id = collecte.rows[0]?.id;
  expectEqual('elle sort 10 kg a J-5', Number((await actives(5))[0]?.q), 10);

  const premier = await deplacer(id, 4);
  check('la date se change', premier.ok, premier.message ?? '');
  expectEqual('la ration de J-5 est rendue', (await actives(5)).length, 0);
  const retour = await one(client,
    `select r.occurred_on::text as d, r.notes, r.quantity::numeric as q
       from public.inventory_movements r
       join public.inventory_movements o on o.id = r.reverses_movement_id
      where o.item_id = $1 and o.occurred_on = ${jour(5)}`, [item]);
  expectEqual('par une annulation liee de 10 kg', Number(retour?.q), 10);
  expectEqual('datee de l ancienne date',
    retour?.d, (await one(client, `select (${jour(5)})::text as d`)).d);
  check('la note dit pourquoi', /déplacée au .* : ration rendue/.test(retour?.notes ?? ''),
    retour?.notes ?? '');
  expectEqual('la ration sort a J-4, sans plafond indu', Number((await actives(4))[0]?.q), 10);
  expectEqual('le stock reste a 5', await stock(), 5);

  // Une sortie manuelle existe deja a J-3 : pas de doublon.
  await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, destination, operation_id)
     values ($1, $2, $3, 'consumption', 4, ${jour(3)}, 'layer', gen_random_uuid())`,
    [ids.orgA, FERME_RATION, item]));
  const second = await deplacer(id, 3);
  check('la date se change encore', second.ok, second.message ?? '');
  expectEqual('la ration de J-4 est rendue', (await actives(4)).length, 0);
  expectEqual('rien d automatique a J-3, la sortie manuelle suffit',
    (await actives(3)).length, 0);
  expectEqual('le stock vaut 15 - 4', await stock(), 11);

  // Avant toute entree en stock : la collecte passe, rien ne sort.
  const troisieme = await deplacer(id, 9);
  check('une date sans stock ne refuse pas la collecte', troisieme.ok, troisieme.message ?? '');
  expectEqual('et ne sort rien', (await actives(9)).length, 0);

  // Une sortie a J-1 abaisse le stock des jours suivants a 8 kg.
  await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, destination, operation_id)
     values ($1, $2, $3, 'consumption', 3, ${jour(1)}, 'layer', gen_random_uuid())`,
    [ids.orgA, FERME_RATION, item]));
  const quatrieme = await deplacer(id, 2);
  check('retour a J-2', quatrieme.ok, quatrieme.message ?? '');
  expectEqual('la ration se plafonne au point bas du stock a partir de J-2',
    Number((await actives(2))[0]?.q), 8);
  expectEqual('le stock vaut 0', await stock(), 0);

  const notes = await asUser(client, ids.aOperator, () => tenter(client,
    `update public.egg_collections set trays = 4 where id = $1`, [id]));
  check('corriger le nombre d oeufs passe', notes.ok, notes.message ?? '');
  expectEqual('sans toucher a la ration', Number((await actives(2))[0]?.q), 8);
  expectEqual('ni au stock', await stock(), 0);
}

// =====================================================================
async function retablir(client, vendre, statut, jour) {
  group('Recette 2 : retablir une vente ou une depense par une fonction');

  const vente = (await vendre(FERME_RETABLIR)).rows[0]?.r.sale_id;
  await asUser(client, ids.aOperator, () => tenter(client,
    `select public.cancel_sale($1)`, [vente]));
  const restaurer = (user, id) => asUser(client, user, () => tenter(client,
    `select public.restore_sale($1) as r`, [id]));

  const etranger = await restaurer(ids.bManager, vente);
  expectEqual('une autre organisation est refusee', etranger.code, '42501');
  expectEqual('comme une vente inexistante', etranger.message,
    (await restaurer(ids.bManager, INCONNU)).message);
  const sansBloc = await restaurer(ids.aManager, vente);
  expectEqual('un responsable sans le bloc Ventes est refuse', sansBloc.code, '42501');
  expectEqual('la vente reste annulee', await statut('sales', vente), 'cancelled');

  const avant = Number((await one(client,
    `select count(*)::int as n from public.audit_log where entity_id = $1`, [vente])).n);
  const ok = await restaurer(ids.aOperator, vente);
  check('le gestionnaire la retablit', ok.ok, ok.message ?? '');
  expectEqual('sans dire qu elle l etait deja', ok.rows[0]?.r.already_confirmed, false);
  expectEqual('elle est confirmee', await statut('sales', vente), 'confirmed');
  expectEqual('le journal garde la trace', Number((await one(client,
    `select count(*)::int as n from public.audit_log where entity_id = $1`, [vente])).n) - avant, 1);
  const encore = await restaurer(ids.aOperator, vente);
  expectEqual('un second appel le dit', encore.rows[0]?.r.already_confirmed, true);

  const depense = (await one(client,
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, status,
        incurred_on, operation_id)
     values ($1, $2, 'health', 20000, 'GNF', 'cancelled', ${jour(1)}, gen_random_uuid())
     returning id`, [ids.orgA, FERME_RETABLIR])).id;
  const restaurerDepense = (user, id) => asUser(client, user, () => tenter(client,
    `select public.restore_expense($1) as r`, [id]));
  expectEqual('depense : une autre organisation est refusee',
    (await restaurerDepense(ids.bManager, depense)).code, '42501');
  const depenseOk = await restaurerDepense(ids.aOperator, depense);
  check('le gestionnaire retablit la depense', depenseOk.ok, depenseOk.message ?? '');
  expectEqual('elle est confirmee', await statut('expenses', depense), 'confirmed');
  expectEqual('le journal garde la trace', Number((await one(client,
    `select count(*)::int as n from public.audit_log
      where entity_id = $1 and entity_type = 'expenses'`, [depense])).n), 1);

  const aliment = (await one(client,
    `insert into public.inventory_items
       (organization_id, farm_id, name, category, unit, livestock_category)
     values ($1, $2, 'Aliment retablir', 'feed', 'kg', 'layer') returning id`,
    [ids.orgA, FERME_RETABLIR])).id;
  const achat = await asUser(client, ids.aOperator, () => tenter(client,
    `select public.record_feed_purchase(
       p_farm_id => $1, p_item_id => $2, p_amount => 50000,
       p_incurred_on => current_date, p_package_count => 1, p_package_unit => 'kg',
       p_operation_id => gen_random_uuid()) as r`, [FERME_RETABLIR, aliment]));
  check('un achat d aliment', achat.ok, achat.message ?? '');
  const achatId = achat.rows[0]?.r.expense_id;
  await asUser(client, ids.aOperator, () => tenter(client,
    `select public.cancel_feed_purchase($1, 'livraison refusée', gen_random_uuid())`,
    [achatId]));
  const refus = await restaurerDepense(ids.aOperator, achatId);
  expectEqual('un achat d aliment annule ne se retablit pas', refus.code, '22023');
  expectEqual('il reste annule', await statut('expenses', achatId), 'cancelled');
}

// =====================================================================
async function introuvable(client, vendre) {
  group('Recette 2 : introuvable, sans rien reveler');

  const vente = (await vendre(FERME_RETABLIR)).rows[0]?.r.sale_id;
  const annuler = (id) => asUser(client, ids.bManager, () => tenter(client,
    `select public.cancel_sale($1)`, [id]));
  const autre = await annuler(vente);
  const absente = await annuler(INCONNU);
  expectEqual('cancel_sale : meme code', autre.code, absente.code);
  expectEqual('cancel_sale : meme message', autre.message, absente.message);
  expectEqual('qui dit introuvable', absente.message, 'Vente introuvable');

  for (const [nom, sql] of [
    ['cancel_feed_purchase',
      `select public.cancel_feed_purchase($1, 'motif', gen_random_uuid())`],
    ['correct_feed_purchase',
      `select public.correct_feed_purchase(
         p_expense_id => $1, p_amount => 1, p_incurred_on => current_date,
         p_package_count => 1, p_package_unit => 'kg', p_reason => 'motif',
         p_operation_id => gen_random_uuid())`],
  ]) {
    const a = await asUser(client, ids.bManager, () => tenter(client, sql, [ids.expenseConfirmed]));
    const b = await asUser(client, ids.bManager, () => tenter(client, sql, [INCONNU]));
    expectEqual(`${nom} : meme message`, a.message, b.message);
    expectEqual(`${nom} : introuvable`, b.message, 'Dépense introuvable');

    const src = (await one(client,
      `select prosrc from pg_proc where oid = $1::regproc`, [`public.${nom}`])).prosrc;
    check(`${nom} : les droits avant le verrou`,
      src.indexOf('require_farm_duty') > -1
        && src.indexOf('require_farm_duty') < src.indexOf('for update'));
  }
}

// =====================================================================
async function refusEnMajuscule(client) {
  group('Recette 2 : chaque refus commence par une majuscule');

  const minuscules = (await client.query(
    `select n.nspname || '.' || p.proname as fn, m[1] as msg
       from pg_proc p
       join pg_namespace n on n.oid = p.pronamespace
       cross join lateral regexp_matches(
         p.prosrc, 'raise\\s+exception\\s+''([^'']*)''', 'gi') m
      where n.nspname in ('app', 'public')
        and m[1] ~ '^[a-zàâäçéèêëîïôöûùüÿœæ]'`)).rows;
  expectEqual('aucun message en minuscule', minuscules.length, 0);
  for (const r of minuscules.slice(0, 5)) check(`${r.fn} : ${r.msg}`, false);
}

// =====================================================================
async function fermeChoisie(client) {
  group('ADR-060 : la ferme choisie se garde dans le compte');

  const choisir = (user, ferme) => asUser(client, user, () => tenter(client,
    `select public.set_selected_farm($1)`, [ferme]));
  const lue = async (user) => (await asUser(client, user, () => tenter(client,
    `select farm_id from public.farm_selections`))).rows;

  check('le responsable choisit une ferme', (await choisir(ids.aManager, ids.farmA2)).ok);
  check('puis une autre', (await choisir(ids.aManager, FERME_CHOIX)).ok);
  const lignes = await lue(ids.aManager);
  expectEqual('une seule ligne', lignes.length, 1);
  expectEqual('la derniere choisie', lignes[0]?.farm_id, FERME_CHOIX);
  expectEqual('l autre organisation ne la lit pas', (await lue(ids.bManager)).length, 0);

  const etrangere = await choisir(ids.bManager, ids.farmA1);
  const absente = await choisir(ids.bManager, INCONNU);
  expectEqual('une ferme d une autre organisation est refusee', etrangere.code, '42501');
  expectEqual('comme une ferme inexistante', etrangere.message, absente.message);
  expectEqual('et le dit', absente.message, 'Ferme hors de votre périmètre');
  expectEqual('hors perimetre pour un gestionnaire',
    (await choisir(ids.aOperator, ids.farmA2)).code, '42501');

  const direct = await asUser(client, ids.aManager, () => tenter(client,
    `insert into public.farm_selections (user_id, organization_id, farm_id)
     values ($1, $2, $3)`, [ids.aManager, ids.orgA, ids.farmA1]));
  expectEqual('aucune ecriture directe', direct.code, '42501');

  check('le gestionnaire choisit sa ferme', (await choisir(ids.aOperator, FERME_CHOIX)).ok);
  await client.query(
    `delete from public.farm_members where farm_id = $1 and user_id = $2`,
    [FERME_CHOIX, ids.aOperator]);
  expectEqual('detache, il ne la lit plus : retour a la ferme par defaut',
    (await lue(ids.aOperator)).length, 0);

  await client.query(
    `insert into public.farms (id, organization_id, name) values ($1, $2, 'Recette 2 vide')`,
    [FERME_VIDE, ids.orgA]);
  check('le responsable choisit une ferme vide', (await choisir(ids.aManager, FERME_VIDE)).ok);
  await client.query(`delete from public.farms where id = $1`, [FERME_VIDE]);
  expectEqual('une ferme supprimee emporte le choix', Number((await tenter(client,
    `select count(*)::int as n from public.farm_selections where farm_id = $1`,
    [FERME_VIDE])).rows[0]?.n), 0);
  expectEqual('et le responsable retombe sur la ferme par defaut',
    (await lue(ids.aManager)).length, 0);
}
