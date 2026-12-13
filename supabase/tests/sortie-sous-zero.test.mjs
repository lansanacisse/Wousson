// Aucune sortie de cheptel ne fait passer l'effectif sous zero, a aucune
// date a partir de la sienne. Le transfert lit le point bas, pas
// l'effectif du jour.
//
// Trois fermes creees ici, annulees a la fin.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const SORTIES = 'a0000000-0000-4000-8000-000000500001';
const ENVOI = 'a0000000-0000-4000-8000-000000500002';
const ACCUEIL = 'a0000000-0000-4000-8000-000000500003';
const ENTREES = 'a0000000-0000-4000-8000-000000500004';
const RECUES = 'a0000000-0000-4000-8000-000000500005';

async function tenter(client, sql, params = []) {
  await client.query('savepoint sous_zero_try');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint sous_zero_try');
    return { ok: true, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint sous_zero_try');
    await client.query('release savepoint sous_zero_try');
    return { ok: false, rows: [], code: error.code, message: error.message };
  }
}

const one = async (client, sql, params = []) =>
  (await client.query(sql, params)).rows[0];

export async function run(client) {
  await client.query('savepoint sous_zero');
  try {
    await parcours(client);
  } finally {
    await client.query('rollback to savepoint sous_zero');
    await client.query('release savepoint sous_zero');
  }
}

async function parcours(client) {
  const { j } = await one(client,
    `select (now() at time zone o.timezone)::date::text as j
       from public.organizations o where o.id = $1`, [ids.orgA]);
  const jour = (decalage) => `(date '${j}' - ${decalage})`;
  const affiche = async (decalage) => (await one(client,
    `select to_char(${jour(decalage)}, 'DD/MM/YYYY') as d`)).d;

  for (const [ferme, nom] of [[SORTIES, 'Sorties'], [ENVOI, 'Envoi'], [ACCUEIL, 'Accueil'],
                              [ENTREES, 'Entrees'], [RECUES, 'Recues']]) {
    await client.query(
      `insert into public.farms (id, organization_id, name) values ($1, $2, $3)`,
      [ferme, ids.orgA, nom]);
    await client.query(
      `insert into public.farm_members (organization_id, farm_id, user_id)
       values ($1, $2, $3)`, [ids.orgA, ferme, ids.aOperator]);
  }

  const evenement = (ferme, type, quantite, decalage, { initial = false, categorie = 'layer' } = {}) =>
    client.query(
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity,
          occurred_on, is_initial, operation_id)
       values ($1, $2, $3, $4, $5, ${jour(decalage)}, $6, gen_random_uuid())
       returning id`,
      [ids.orgA, ferme, categorie, type, quantite, initial]);

  const sortir = (ferme, type, quantite, decalage, categorie = 'layer') =>
    asUser(client, ids.aOperator, () => tenter(client,
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity,
          occurred_on, operation_id, created_by)
       values ($1, $2, $3, $4, $5, ${jour(decalage)}, gen_random_uuid(), $6)
       returning id`,
      [ids.orgA, ferme, categorie, type, quantite, ids.aOperator]));

  // ===================================================================
  group('Cheptel : aucune sortie sous zero');
  // ===================================================================

  await evenement(SORTIES, 'arrival', 100, 10, { initial: true });

  const mortalite = await sortir(SORTIES, 'mortality', 101, 0);
  expectEqual('101 mortes sur 100 pondeuses : refuse', mortalite.code, '23514');
  expectEqual('le message donne l effectif disponible', mortalite.message,
    `La ferme ne compte que 100 pondeuses disponibles à partir du ${await affiche(0)}`);

  const reforme = await sortir(SORTIES, 'culling', 150, 3);
  expectEqual('150 reformees sur 100 : refuse', reforme.code, '23514');

  const poussins = await sortir(SORTIES, 'mortality', 1, 0, 'chick');
  expectEqual('un poussin mort sans poussin : refuse', poussins.code, '23514');
  expectEqual('le message parle des poussins', poussins.message,
    `La ferme ne compte que 0 poussins disponibles à partir du ${await affiche(0)}`);

  const recente = await sortir(SORTIES, 'mortality', 30, 2);
  check('30 mortes il y a deux jours : acceptees', recente.ok, recente.message ?? '');

  const passee = await sortir(SORTIES, 'mortality', 80, 5);
  expectEqual('80 mortes il y a cinq jours rendraient le jour -2 negatif : refuse',
    passee.code, '23514');
  expectEqual('70 disponibles a partir de cette date', passee.message,
    `La ferme ne compte que 70 pondeuses disponibles à partir du ${await affiche(5)}`);

  const juste = await sortir(SORTIES, 'mortality', 70, 5);
  check('70 mortes il y a cinq jours : acceptees', juste.ok, juste.message ?? '');
  const reste = await one(client,
    `select public.farm_population_at($1, ${jour(0)}, 'layer') as n`, [SORTIES]);
  expectEqual('l effectif tombe a zero, pas en dessous', reste.n, 0);

  const gonfle = await tenter(client,
    `update public.livestock_events set quantity = 71 where id = $1`,
    [juste.rows[0]?.id]);
  check('une sortie modifiee au-dela : refusee',
    /disponibles/.test(gonfle.message ?? ''), gonfle.message ?? 'acceptee');
  const reduite = await tenter(client,
    `update public.livestock_events set quantity = 60 where id = $1`,
    [juste.rows[0]?.id]);
  check('une sortie modifiee en deca : acceptee', reduite.ok, reduite.message ?? '');

  // ===================================================================
  group('Cheptel : le transfert lit le point bas');
  // ===================================================================

  // 100 il y a dix jours, 90 morts il y a quatre jours, 100 arrives il y a
  // deux jours : 110 aujourd'hui, mais 10 seulement le jour -4.
  await evenement(ENVOI, 'arrival', 100, 10, { initial: true });
  await evenement(ENVOI, 'mortality', 90, 4);
  await evenement(ENVOI, 'arrival', 100, 2);

  const transferer = (quantite, decalage) => asUser(client, ids.aOperator, () => tenter(client,
    `select public.record_farm_transfer($1, $2, $3, ${jour(decalage)}, gen_random_uuid())`,
    [ENVOI, ACCUEIL, quantite]));

  const tropTot = await transferer(50, 6);
  check('50 envoyees il y a six jours : refuse malgre 110 aujourd hui', !tropTot.ok,
    tropTot.message ?? '');
  expectEqual('10 disponibles a partir de cette date', tropTot.message,
    `La ferme ne compte que 10 pondeuses disponibles à partir du ${await affiche(6)}`);

  const possible = await transferer(10, 6);
  check('10 envoyees il y a six jours : accepte', possible.ok, possible.message ?? '');
  const recu = await one(client,
    `select public.farm_population_at($1, ${jour(0)}, 'layer') as n`, [ACCUEIL]);
  expectEqual('la ferme d accueil les compte', recu.n, 10);

  const sortieDirecte = await asUser(client, ids.aOperator, () => tenter(client,
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity, occurred_on,
        transfer_group_id, counterpart_farm_id, operation_id, created_by)
     values ($1, $2, 'layer', 'transfer_out', 5, ${jour(6)}, gen_random_uuid(), $3,
             gen_random_uuid(), $4)`,
    [ids.orgA, ENVOI, ACCUEIL, ids.aOperator]));
  check('un transfert sortant insere a la main : refuse aussi',
    /disponibles/.test(sortieDirecte.message ?? ''), sortieDirecte.message ?? 'accepte');

  // ===================================================================
  group('Cheptel : le resultat compte, quel que soit le geste');
  // ===================================================================

  // 10 pondeuses il y a dix jours, 50 arrivees il y a huit jours, 40 mortes
  // il y a cinq jours : 20 a partir de ce jour-la. Ecritures sans session.
  await evenement(ENTREES, 'arrival', 10, 10, { initial: true });
  const arrivage = (await evenement(ENTREES, 'arrival', 50, 8)).rows[0].id;
  const mortes = (await evenement(ENTREES, 'mortality', 40, 5)).rows[0].id;

  const passerait = (r) => /passerait à/.test(r.message ?? '');

  const baisse = await tenter(client,
    'update public.livestock_events set quantity = 20 where id = $1', [arrivage]);
  check('un arrivage consomme ne baisse pas sous la consommation',
    passerait(baisse), baisse.message ?? 'accepte');
  check('et le message dit le point bas', /passerait à -10 le/.test(baisse.message ?? ''),
    baisse.message ?? '');

  const report = await tenter(client,
    `update public.livestock_events set occurred_on = ${jour(3)} where id = $1`, [arrivage]);
  check('une entree ne se reporte pas apres ce qu elle a nourri',
    passerait(report), report.message ?? 'accepte');

  const ailleurs = await tenter(client,
    'update public.livestock_events set farm_id = $2 where id = $1', [arrivage, ACCUEIL]);
  check('une entree ne change pas de ferme en laissant un trou',
    passerait(ailleurs), ailleurs.message ?? 'accepte');

  const annulation = await tenter(client,
    'update public.livestock_events set cancelled_at = now() where id = $1', [arrivage]);
  check('un arrivage consomme ne s annule pas, meme hors de sa fonction',
    passerait(annulation), annulation.message ?? 'accepte');

  const effacement = await tenter(client,
    'delete from public.livestock_events where id = $1', [arrivage]);
  check('un arrivage consomme ne s efface pas, meme sans session',
    passerait(effacement), effacement.message ?? 'accepte');

  const deplacee = await tenter(client,
    'update public.livestock_events set farm_id = $2 where id = $1', [mortes, ACCUEIL]);
  check('une sortie ne passe pas a une ferme qui n a pas ces betes',
    /disponibles/.test(deplacee.message ?? ''), deplacee.message ?? 'acceptee');

  const legere = await tenter(client,
    'update public.livestock_events set quantity = 45 where id = $1', [arrivage]);
  check('une baisse que le cheptel supporte passe', legere.ok, legere.message ?? '');

  // Un transfert recu puis consomme ne s'efface pas, ni ne baisse.
  const recu2 = (await client.query(
    `insert into public.livestock_events
       (organization_id, farm_id, category, event_type, quantity, occurred_on,
        transfer_group_id, counterpart_farm_id, operation_id)
     values ($1, $2, 'layer', 'transfer_in', 30, ${jour(8)}, gen_random_uuid(), $3,
             gen_random_uuid())
     returning id`, [ids.orgA, RECUES, ENVOI])).rows[0].id;
  await evenement(RECUES, 'mortality', 20, 4);
  const sansRecu = await tenter(client,
    'delete from public.livestock_events where id = $1', [recu2]);
  check('un transfert recu et consomme ne s efface pas',
    passerait(sansRecu), sansRecu.message ?? 'accepte');
  const recuBaisse = await tenter(client,
    'update public.livestock_events set quantity = 10 where id = $1', [recu2]);
  check('ni ne baisse sous la consommation',
    passerait(recuBaisse), recuBaisse.message ?? 'accepte');
}
