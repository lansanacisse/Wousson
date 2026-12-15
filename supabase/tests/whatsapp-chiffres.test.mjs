// Demander ses chiffres par WhatsApp (ADR-065).
//
// `whatsapp_figures` est appelée au nom du membre : la RLS choisit les
// fermes, rien d'autre. Les chiffres sont comparés à un calcul de
// référence refait ici, en JavaScript, depuis les lignes brutes.

import { asAnon, asUser, check, expectDenied, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const FROM = '2026-07-06'; // un lundi
const TO = '2026-07-12';

const SIGN = { arrival: 1, transfer_in: 1, laying_start_in: 1, mortality: -1, culling: -1, transfer_out: -1, laying_start_out: -1 };

function days(from, to) {
  const out = [];
  for (let d = new Date(`${from}T00:00:00Z`); d <= new Date(`${to}T00:00:00Z`); d.setUTCDate(d.getUTCDate() + 1)) {
    out.push(d.toISOString().slice(0, 10));
  }
  return out;
}

/** Le calcul de référence, ferme par ferme, sans aucune fonction SQL du produit. */
async function reference(client, farmId) {
  const events = (await client.query(
    `select event_type, quantity, occurred_on::text as day from public.livestock_events
      where farm_id = $1 and category = 'layer' and cancelled_at is null`,
    [farmId],
  )).rows;
  const collections = (await client.query(
    `select collection_date::text as day, trays * 30 + units as eggs, broken from public.egg_collections
      where farm_id = $1 and collection_date between $2 and $3`,
    [farmId, FROM, TO],
  )).rows;
  const population = (day) => events.filter((e) => e.day <= day).reduce((s, e) => s + SIGN[e.event_type] * e.quantity, 0);
  const inPeriod = events.filter((e) => e.day >= FROM && e.day <= TO);
  return {
    eggs: collections.reduce((s, c) => s + c.eggs, 0),
    broken: collections.reduce((s, c) => s + c.broken, 0),
    collection_days: collections.length,
    layer_days: collections.reduce((s, c) => s + population(c.day), 0),
    layer_deaths: inPeriod.filter((e) => e.event_type === 'mortality').reduce((s, e) => s + e.quantity, 0),
    layer_cullings: inPeriod.filter((e) => e.event_type === 'culling').reduce((s, e) => s + e.quantity, 0),
    layers_at_end: population(TO),
    has_layers: events.some((e) => e.day <= TO),
  };
}

const same = (description, actual, expected) => expectEqual(description, JSON.stringify(actual), JSON.stringify(expected));

/**
 * Les fermes qu'un compte doit voir, d'après ses appartenances : toutes
 * celles de l'organisation pour un responsable actif, les fermes rattachées
 * pour un autre membre actif. Les suites précédentes en ajoutent : la
 * référence se relit au moment du test.
 */
async function visibleFarms(client, userId) {
  const r = await client.query(
    `select f.id from public.farms f
      where f.is_active and exists (
        select 1 from public.organization_members m
         where m.user_id = $1 and m.status = 'active' and m.organization_id = f.organization_id
           and (m.role = 'farm_manager'
                or exists (select 1 from public.farm_members fm where fm.farm_id = f.id and fm.user_id = $1)))
      order by f.id`,
    [userId],
  );
  return r.rows.map((x) => x.id);
}

const figures = (client, from = FROM, to = TO) =>
  client.query('select * from public.whatsapp_figures($1::date, $2::date)', [from, to]).then((r) => r.rows);

function asNumbers(row) {
  return {
    eggs: Number(row.eggs),
    broken: Number(row.broken),
    collection_days: Number(row.collection_days),
    layer_days: Number(row.layer_days),
    layer_deaths: Number(row.layer_deaths),
    layer_cullings: Number(row.layer_cullings),
    layers_at_end: Number(row.layers_at_end),
    has_layers: row.has_layers,
  };
}

async function seed(client) {
  // Ferme A1 : 1 000 pondeuses en janvier ; en juillet, une arrivée, des
  // mortes, des réformées, un arrivage annulé, et cinq collectes sur sept
  // jours. Ferme A2 : des collectes, aucune pondeuse. Ferme B1 : des
  // collectes que personne de A ne doit voir.
  await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity, occurred_on, is_initial, operation_id, cancelled_at)
     values ($1, $2, 'layer', 'arrival', 200, date '2026-07-08', false, gen_random_uuid(), null),
            ($1, $2, 'layer', 'mortality', 4, date '2026-07-07', false, gen_random_uuid(), null),
            ($1, $2, 'layer', 'culling', 10, date '2026-07-09', false, gen_random_uuid(), null),
            ($1, $2, 'layer', 'arrival', 50, date '2026-07-10', false, gen_random_uuid(), now()),
            ($1, $2, 'layer', 'mortality', 3, date '2026-07-13', false, gen_random_uuid(), null),
            ($1, $2, 'chick', 'arrival', 500, date '2026-07-06', false, gen_random_uuid(), null),
            ($1, $2, 'chick', 'mortality', 7, date '2026-07-07', false, gen_random_uuid(), null)`,
    [ids.orgA, ids.farmA1],
  );
  await client.query(
    `insert into public.egg_collections (organization_id, farm_id, collection_date, trays, units, broken, operation_id)
     values ($1, $2, date '2026-07-06', 28, 5, 3, gen_random_uuid()),
            ($1, $2, date '2026-07-07', 29, 0, 0, gen_random_uuid()),
            ($1, $2, date '2026-07-09', 33, 12, 6, gen_random_uuid()),
            ($1, $2, date '2026-07-10', 34, 1, 2, gen_random_uuid()),
            ($1, $2, date '2026-07-12', 35, 0, 1, gen_random_uuid()),
            ($1, $2, date '2026-07-13', 99, 0, 0, gen_random_uuid()),
            ($1, $3, date '2026-07-08', 10, 0, 1, gen_random_uuid()),
            ($4, $5, date '2026-07-08', 77, 7, 7, gen_random_uuid())`,
    [ids.orgA, ids.farmA1, ids.farmA2, ids.orgB, ids.farmB1],
  );
}

export async function run(client) {
  await client.query('savepoint chiffres');
  try {
    await seed(client);
    await checks(client);
  } finally {
    await client.query('rollback to savepoint chiffres');
    await client.query('release savepoint chiffres');
  }
}

async function checks(client) {
  // ===================================================================
  group('Chiffres WhatsApp : la fonction ne reçoit que deux dates');
  // ===================================================================

  const fn = (await client.query(
    `select p.prosecdef, pg_get_function_identity_arguments(p.oid) as args,
            has_function_privilege('anon', p.oid, 'execute') as anon,
            has_function_privilege('service_role', p.oid, 'execute') as service,
            has_function_privilege('authenticated', p.oid, 'execute') as auth
       from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and p.proname = 'whatsapp_figures'`,
  )).rows;
  expectEqual('une seule fonction', fn.length, 1);
  expectEqual('ni organisation ni ferme en paramètre', fn[0].args, 'p_from date, p_to date');
  check('security invoker : la RLS du membre s’applique', fn[0].prosecdef === false);
  check('authenticated peut l’appeler', fn[0].auth === true);
  check('anon ne peut pas l’appeler', fn[0].anon === false);
  check('service_role ne peut pas l’appeler : il verrait toutes les organisations', fn[0].service === false);
  expectEqual(
    'anon est refusé',
    await asAnon(client, () => expectDenied(client, `select * from public.whatsapp_figures(date '${FROM}', date '${TO}')`)),
    '42501',
  );

  // ===================================================================
  group('Chiffres WhatsApp : comparés au calcul de référence');
  // ===================================================================

  const manager = await asUser(client, ids.aManager, () => figures(client));
  const byFarm = Object.fromEntries(manager.map((r) => [r.farm_id, r]));
  for (const farm of [ids.farmA1, ids.farmA2]) {
    const ref = await reference(client, farm);
    same(`ferme ${farm.slice(-2)} : chiffres de référence`, asNumbers(byFarm[farm]), ref);
  }
  const a1 = asNumbers(byFarm[ids.farmA1]);
  // À la main : 845 + 870 + 1 002 + 1 021 + 1 050 ; le 13 est hors période.
  expectEqual('œufs de A1, comptés à la main', a1.eggs, 4788);
  expectEqual('cassés de A1', a1.broken, 12);
  expectEqual('jours de collecte de A1', a1.collection_days, 5);
  expectEqual('mortes : celle du 13 et les poussins ne comptent pas', a1.layer_deaths, 4);
  expectEqual('réformées', a1.layer_cullings, 10);
  const juin = asNumbers((await asUser(client, ids.aManager, () => figures(client, '2026-07-05', '2026-07-05'))).find((r) => r.farm_id === ids.farmA1));
  expectEqual('pondeuses à la fin : la veille, + 200 - 4 - 10, l’arrivage annulé ne compte pas', a1.layers_at_end, juin.layers_at_end + 186);
  check('A2 : pas de pondeuse déclarée', byFarm[ids.farmA2].has_layers === false);
  expectEqual('A2 : zéro pondeuse-jour', Number(byFarm[ids.farmA2].layer_days), 0);

  const empty = await asUser(client, ids.aManager, () => figures(client, '2026-08-03', '2026-08-04'));
  check('période sans collecte : chaque ferme a sa ligne', [ids.farmA1, ids.farmA2].every((f) => empty.some((r) => r.farm_id === f)));
  expectEqual('période inversée : rien', (await asUser(client, ids.aManager, () => figures(client, TO, FROM))).length, 0);

  // ===================================================================
  group('Chiffres WhatsApp : isolement');
  // ===================================================================

  const farmsOf = (rows) => rows.map((r) => r.farm_id).sort();
  const orgOf = async (farmIds) =>
    (await client.query('select distinct organization_id from public.farms where id = any($1::uuid[])', [farmIds])).rows.map((r) => r.organization_id);

  for (const [who, userId] of [['le responsable de A', ids.aManager], ['le gestionnaire de A', ids.aOperator], ['le responsable de B', ids.bManager], ['le compte témoin', ids.orphan], ['le membre suspendu', ids.aSuspended]]) {
    const seen = farmsOf(await asUser(client, userId, () => figures(client)));
    same(`${who} voit exactement ses fermes`, seen, await visibleFarms(client, userId));
  }
  const fromA = farmsOf(manager);
  check('le responsable de A ne voit jamais B1', !fromA.includes(ids.farmB1));
  same('le responsable de A ne voit que son organisation', await orgOf(fromA), [ids.orgA]);
  const operator = farmsOf(await asUser(client, ids.aOperator, () => figures(client)));
  check('le gestionnaire voit A1, pas A2 qui ne lui est pas rattachée', operator.includes(ids.farmA1) && !operator.includes(ids.farmA2));
  const b = await asUser(client, ids.bManager, () => figures(client));
  check('le responsable de B ne voit ni A1 ni A2', !farmsOf(b).includes(ids.farmA1) && !farmsOf(b).includes(ids.farmA2));
  same('le responsable de B ne voit que son organisation', await orgOf(farmsOf(b)), [ids.orgB]);
  expectEqual('B1 : ses œufs, pas ceux de A', Number(b.find((r) => r.farm_id === ids.farmB1).eggs), (await reference(client, ids.farmB1)).eggs);
  expectEqual('un membre suspendu ne voit rien', (await asUser(client, ids.aSuspended, () => figures(client))).length, 0);
}
