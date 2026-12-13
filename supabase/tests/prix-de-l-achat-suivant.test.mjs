// L'aliment sorti sans prix prend le prix de l'achat qui suit (ADR-063).
//
// Recette du 12 decembre 2026 : 300 kg d'aliment pondeuse sortis d'un
// stock initial sans prix, puis un achat avec prix. Les 300 kg doivent peser
// au prix de cet achat. Sans achat, ils restent sans prix. Un mois clos ne
// bouge pas.
//
// Trois fermes creees ici, annulees a la fin.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const OUVERT = 'a0000000-0000-4000-8000-000000ace001';
const CLOS_AVANT = 'a0000000-0000-4000-8000-000000ace002';
const CLOS_APRES = 'a0000000-0000-4000-8000-000000ace003';

async function tenter(client, sql, params = []) {
  await client.query('savepoint achat_suivant_try');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint achat_suivant_try');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint achat_suivant_try');
    await client.query('release savepoint achat_suivant_try');
    return { ok: false, rows: [], code: error.code, message: error.message };
  }
}

const one = async (client, sql, params = []) =>
  (await client.query(sql, params)).rows[0];

export async function run(client) {
  await client.query('savepoint achat_suivant');
  try {
    await parcours(client);
  } finally {
    await client.query('rollback to savepoint achat_suivant');
    await client.query('release savepoint achat_suivant');
  }
}

async function parcours(client) {
  const { j, m } = await one(client,
    `select (now() at time zone o.timezone)::date::text as j,
            (date_trunc('month', (now() at time zone o.timezone)::date::timestamp)
               - interval '1 month')::date::text as m
       from public.organizations o where o.id = $1`, [ids.orgA]);
  const jour = (decalage) => `(date '${j}' - ${decalage})`;
  // Le mois precedent, jour n (1 = premier du mois).
  const passe = (n) => `(date '${m}' + ${n - 1})`;

  // Une ferme, 100 pondeuses, un aliment sans ration automatique, 1 000 kg
  // de stock initial sans prix, 300 kg sortis et 10 alveoles ramassees le
  // jour `sortie`.
  const ferme = async (id, nom, ouverture, sortie) => {
    await client.query(
      `insert into public.farms (id, organization_id, name) values ($1, $2, $3)`,
      [id, ids.orgA, nom]);
    await client.query(
      `insert into public.farm_members (organization_id, farm_id, user_id)
       values ($1, $2, $3)`, [ids.orgA, id, ids.aOperator]);
    await client.query(
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity,
          occurred_on, is_initial, operation_id)
       values ($1, $2, 'layer', 'arrival', 100, ${ouverture}, true, gen_random_uuid())`,
      [ids.orgA, id]);
    const item = await one(client,
      `insert into public.inventory_items
         (organization_id, farm_id, name, category, unit, livestock_category)
       values ($1, $2, 'Aliment pondeuse', 'feed', 'kg', 'layer') returning id`,
      [ids.orgA, id]);
    await client.query(
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, is_opening, operation_id)
       values ($1, $2, $3, 'adjustment_in', 1000, ${ouverture}, true, gen_random_uuid())`,
      [ids.orgA, id, item.id]);
    await client.query(
      `insert into public.inventory_movements
         (organization_id, farm_id, item_id, movement_type, quantity,
          occurred_on, destination, operation_id)
       values ($1, $2, $3, 'consumption', 300, ${sortie}, 'layer', gen_random_uuid())`,
      [ids.orgA, id, item.id]);
    const collecte = await asUser(client, ids.aOperator, () => tenter(client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units, operation_id)
       values ($1, $2, ${sortie}, 10, 0, gen_random_uuid())`, [ids.orgA, id]));
    check(`${nom} : la collecte est enregistree`, collecte.ok, collecte.message ?? '');
    // Les agregats ne lisent une devise qu'a partir d'une ecriture : une
    // depense d'aujourd'hui, hors des jours lus.
    await client.query(
      `insert into public.expenses
         (organization_id, farm_id, category, amount, currency, status,
          incurred_on, operation_id)
       values ($1, $2, 'energy', 1000, 'GNF', 'confirmed', ${jour(0)},
               gen_random_uuid())`, [ids.orgA, id]);
    return item.id;
  };

  // 200 kg pour 1 000 000 : 5 000 le kilo.
  const acheter = async (id, item, date) => {
    const achat = await asUser(client, ids.aOperator, () => tenter(client,
      `select public.record_feed_purchase(
         p_farm_id => $1, p_item_id => $2, p_amount => 1000000,
         p_incurred_on => ${date}, p_package_count => 200, p_package_unit => 'kg',
         p_operation_id => gen_random_uuid()) as r`, [id, item]));
    check('l achat de 200 kg a 5 000 entre en stock', achat.ok, achat.message ?? '');
  };

  const coutDu = (id, date) => asUser(client, ids.aManager, () => one(client,
    `select feed_cost::numeric as feed_cost, unvalued_feed::numeric as unvalued,
            cost_per_tray::numeric as cost_per_tray,
            operating_margin::numeric as margin
       from public.production_cost_by_period($1, 'day', ${date}, ${date})
      where currency = 'GNF'`, [id]));

  const clore = (id, mois, quand) => client.query(
    `insert into public.period_closures (organization_id, farm_id, period_month, closed_at)
     values ($1, $2, date '${mois}', ${quand})`, [ids.orgA, id]);

  // ===================================================================
  group('ADR-063 : la sortie sans prix prend le prix de l achat qui suit');
  // ===================================================================

  const aliment = await ferme(OUVERT, 'Achat suivant', jour(6), jour(4));

  const avant = await coutDu(OUVERT, jour(4));
  expectEqual('sans achat, 300 kg restent sans prix', Number(avant.unvalued), 300);
  expectEqual('et le cout par alveole n est pas calcule', avant.cost_per_tray, null);
  expectEqual('l aliment compte a zero', Number(avant.feed_cost), 0);

  await acheter(OUVERT, aliment, jour(2));

  const apres = await coutDu(OUVERT, jour(4));
  expectEqual('les 300 kg pesent au prix de l achat : 1 500 000',
    Number(apres.feed_cost), 1500000);
  expectEqual('plus rien sans prix', Number(apres.unvalued), 0);
  expectEqual('le cout par alveole se calcule : 1 500 000 / 10',
    Number(apres.cost_per_tray), 150000);
  expectEqual('la marge du jour porte l aliment', Number(apres.margin), -1500000);

  const marge = await asUser(client, ids.aManager, () => one(client,
    `select margin::numeric as margin
       from public.finance_by_period($1, 'day', ${jour(4)}, ${jour(4)})
      where currency = 'GNF'`, [OUVERT]));
  expectEqual('finance_by_period lit la meme valorisation', Number(marge?.margin), -1500000);

  const horsMouvement = await one(client,
    `select count(*)::int as n from public.inventory_movements
      where item_id = $1 and unit_cost is null and movement_type = 'consumption'`,
    [aliment]);
  expectEqual('rien n est ecrit sur la sortie : le prix se calcule', horsMouvement.n, 1);

  // Un achat entierement annule ne prete pas son prix.
  const depense = (await one(client,
    `select x.id from public.expenses x
       join public.inventory_movements m on m.id = x.inventory_movement_id
      where m.item_id = $1`, [aliment])).id;
  const annule = await asUser(client, ids.aOperator, () => tenter(client,
    `select public.cancel_feed_purchase($1, 'Achat saisi deux fois', gen_random_uuid())`,
    [depense]));
  check('l achat s annule', annule.ok, annule.message ?? '');
  const sansAchat = await coutDu(OUVERT, jour(4));
  expectEqual('achat annule : les 300 kg redeviennent sans prix',
    Number(sansAchat.unvalued), 300);

  // ===================================================================
  group('ADR-063 : un mois clos ne bouge pas (ADR-016)');
  // ===================================================================

  // Clos avant l'achat : il garde son « Non calcule ».
  const avantClos = await ferme(CLOS_AVANT, 'Clos avant achat', passe(2), passe(5));
  await clore(CLOS_AVANT, m, `now() - interval '1 second'`);
  await acheter(CLOS_AVANT, avantClos, jour(0));
  const fige = await coutDu(CLOS_AVANT, passe(5));
  expectEqual('mois clos avant l achat : toujours sans prix', Number(fige.unvalued), 300);
  expectEqual('et toujours non calcule', fige.cost_per_tray, null);

  const forge = await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.inventory_movements
       (organization_id, farm_id, item_id, movement_type, quantity,
        occurred_on, unit_cost, currency, notes, created_at, operation_id)
     values ($1, $2, $3, 'adjustment_in', 1, ${jour(0)}, 1, 'GNF', 'Retrouvé',
             now() - interval '1 year', gen_random_uuid())
     returning created_at = now() as serveur`,
    [ids.orgA, CLOS_AVANT, avantClos]));
  check('la date d enregistrement est posee par le serveur',
    forge.ok && forge.rows[0]?.serveur === true, forge.message ?? '');
  const toujours = await coutDu(CLOS_AVANT, passe(5));
  expectEqual('une entree antidatee ne rouvre pas le mois clos',
    Number(toujours.unvalued), 300);

  // Achat enregistre avant la cloture : le mois clos le montre, pour toujours.
  const apresClos = await ferme(CLOS_APRES, 'Clos apres achat', passe(2), passe(5));
  await acheter(CLOS_APRES, apresClos, passe(10));
  await clore(CLOS_APRES, m, 'now()');
  const connu = await coutDu(CLOS_APRES, passe(5));
  expectEqual('achat connu a la cloture : 300 kg a 5 000',
    Number(connu.feed_cost), 1500000);
  expectEqual('et le cout par alveole se calcule', Number(connu.cost_per_tray), 150000);
}
