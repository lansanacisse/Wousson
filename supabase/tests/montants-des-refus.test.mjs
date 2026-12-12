// Les montants des refus se lisent comme dans l'application.
//
// Recette du 12 decembre 2026 : « Ce règlement porterait le total encaissé
// à 80.00 pour une vente de 40.00 ». Point decimal, aucune devise, et le
// message s'affiche tel quel chez le client.

import { check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const FINE = ' ';
const INSECABLE = ' ';

async function tenter(client, sql, params = []) {
  await client.query('savepoint montants_try');
  try {
    const r = await client.query(sql, params);
    await client.query('release savepoint montants_try');
    return { ok: true, rows: r.rows };
  } catch (error) {
    await client.query('rollback to savepoint montants_try');
    await client.query('release savepoint montants_try');
    return { ok: false, code: error.code, message: error.message };
  }
}

export async function run(client) {
  await client.query('savepoint montants_des_refus');
  try {
    await parcours(client);
  } finally {
    await client.query('rollback to savepoint montants_des_refus');
    await client.query('release savepoint montants_des_refus');
  }
}

async function parcours(client) {
  group('Un montant de refus s ecrit a la francaise, avec sa devise');

  const cas = [
    [1350000, 'GNF', `1${FINE}350${FINE}000${INSECABLE}GNF`],
    [40, 'XOF', `40${INSECABLE}XOF`],
    [1234.6, 'XAF', `1${FINE}235${INSECABLE}XAF`],
    [80, 'EUR', `80,00${INSECABLE}EUR`],
    [1250.5, 'USD', `1${FINE}250,50${INSECABLE}USD`],
    [0.05, 'EUR', `0,05${INSECABLE}EUR`],
    [-1250.5, 'EUR', `-1${FINE}250,50${INSECABLE}EUR`],
  ];
  for (const [montant, devise, attendu] of cas) {
    const r = await client.query('select app.format_amount($1, $2) as t', [
      montant,
      devise,
    ]);
    expectEqual(`${montant} ${devise}`, r.rows[0].t, attendu);
  }

  const { devise } = (
    await client.query(
      'select default_currency::text as devise from public.organizations where id = $1',
      [ids.orgA],
    )
  ).rows[0];

  const vente = (
    await client.query(
      `insert into public.sales
         (organization_id, farm_id, sale_type, quantity, unit, unit_price,
          currency, status, occurred_on, operation_id)
       values ($1, $2, 'eggs', 1, 'alveole', 1350000, $3, 'confirmed',
               current_date, gen_random_uuid())
       returning id`,
      [ids.orgA, ids.farmA1, devise],
    )
  ).rows[0].id;

  const regler = (montant) =>
    tenter(
      client,
      `insert into public.payments
         (organization_id, sale_id, amount, currency, method, status, paid_on,
          operation_id)
       values ($1, $2, $3, $4, 'cash', 'confirmed', current_date,
               gen_random_uuid())`,
      [ids.orgA, vente, montant, devise],
    );

  const fmt = async (montant) =>
    (
      await client.query('select app.format_amount($1, $2) as t', [
        montant,
        devise,
      ])
    ).rows[0].t;

  group('Le refus d un reglement nomme ses montants lisiblement');

  const premier = await regler(1000000);
  check('un premier reglement passe', premier.ok, premier.message ?? '');

  const second = await regler(1000000);
  expectEqual(
    'le second, trop gros, est refuse avec des montants lisibles',
    second.message,
    `Ce règlement porterait le total encaissé à ${await fmt(2000000)} ` +
      `pour une vente de ${await fmt(1350000)}`,
  );

  group('Le refus de baisser ou d annuler une vente aussi');

  const baisse = await tenter(
    client,
    'update public.sales set unit_price = 500000 where id = $1',
    [vente],
  );
  expectEqual(
    'baisser sous l encaisse',
    baisse.message,
    `Cette vente tomberait à ${await fmt(500000)} alors que ` +
      `${await fmt(1000000)} a déjà été encaissé`,
  );

  const annule = await tenter(
    client,
    `update public.sales set status = 'cancelled' where id = $1`,
    [vente],
  );
  expectEqual(
    'sortir une vente encaissee des comptes',
    annule.message,
    `Cette vente porte ${await fmt(1000000)} déjà encaissé : ` +
      'contre-passer les règlements avant de la sortir des comptes',
  );
}
