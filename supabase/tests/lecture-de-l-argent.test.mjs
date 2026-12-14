// La lecture de l'argent suit les blocs (ADR-064), l'abonnement se lit par le
// responsable, et l'on n'entre que par invitation.
//
// Chaque cas pose les blocs de `aOperator2`, lit, et annule.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const REFUS = '42501';

async function tenter(client, sql, params = []) {
  await client.query('savepoint essai_argent');
  try {
    const { rows, rowCount } = await client.query(sql, params);
    await client.query('release savepoint essai_argent');
    return { ok: true, rows, count: rowCount };
  } catch (error) {
    await client.query('rollback to savepoint essai_argent');
    await client.query('release savepoint essai_argent');
    return { ok: false, rows: [], count: 0, code: error.code, message: error.message };
  }
}

const poserBlocs = (client, blocs) =>
  client.query(
    `update public.organization_members set duties = $3::public.member_duty[]
      where organization_id = $1 and user_id = $2`,
    [ids.orgA, ids.aOperator2, blocs],
  );

export async function run(client) {
  await client.query('savepoint suite_argent');

  // De quoi lire : une vente, un encaissement, une depense, et leurs pieces.
  const { rows: [vente] } = await client.query(
    `insert into public.sales
       (organization_id, farm_id, sale_type, quantity, unit, unit_price,
        currency, status, occurred_on, contact_id, operation_id)
     values ($1, $2, 'other', 1, 'unite', 90000, 'GNF', 'confirmed',
             current_date, $3, gen_random_uuid()) returning id`,
    [ids.orgA, ids.farmA1, ids.contactA1],
  );
  await client.query(
    `insert into public.payments
       (organization_id, sale_id, amount, currency, method, paid_on, status, operation_id)
     values ($1, $2, 40000, 'GNF', 'cash', current_date, 'confirmed', gen_random_uuid())`,
    [ids.orgA, vente.id],
  );
  await client.query(
    `insert into public.receivable_reminders
       (organization_id, contact_id, outstanding_amount, currency, channel, operation_id, created_by)
     select $1, $2, 50000, 'GNF', 'whatsapp', gen_random_uuid(), $3`,
    [ids.orgA, ids.contactA1, ids.aManager],
  );
  await client.query(
    `insert into public.expenses
       (organization_id, farm_id, category, amount, currency, status,
        incurred_on, operation_id)
     values ($1, $2, 'other', 25000, 'GNF', 'confirmed', current_date,
             gen_random_uuid())`,
    [ids.orgA, ids.farmA1],
  );

  const TABLES = ['sales', 'payments', 'receivable_reminders', 'expenses', 'contacts'];
  const lire = async (membre) =>
    asUser(client, membre, async () => {
      const vu = {};
      for (const table of TABLES) {
        vu[table] =
          (await tenter(client, `select 1 from public.${table} where organization_id = $1`, [ids.orgA]))
            .count > 0;
      }
      vu.sale_balances =
        (await tenter(client, 'select 1 from public.sale_balances where farm_id = $1', [ids.farmA1]))
          .count > 0;
      const finance = await tenter(
        client,
        `select * from public.finance_by_period($1, 'month', current_date, current_date)
          where currency = 'GNF'`,
        [ids.farmA1],
      );
      vu.finance = finance.rows[0] ?? null;
      vu.cout = await tenter(
        client,
        `select * from public.production_cost_by_period($1, 'month', current_date, current_date)`,
        [ids.farmA1],
      );
      vu.collectes =
        (await tenter(client, 'select 1 from public.egg_collections where farm_id = $1', [ids.farmA1]))
          .count > 0;
      return vu;
    });
  const tables = (vu) =>
    [...TABLES, 'sale_balances'].filter((t) => vu[t]).sort().join(',');

  // ===================================================================
  group('Argent : un membre ne lit que le côté de son bloc (ADR-064)');
  // ===================================================================

  const complet = await lire(ids.aManager);
  expectEqual(
    'le responsable lit tout',
    tables(complet),
    'contacts,expenses,payments,receivable_reminders,sale_balances,sales',
  );
  check('et sa marge', complet.finance !== null && complet.finance.margin !== null);

  for (const blocs of [[], ['collection'], ['inventory'], ['collection', 'inventory']]) {
    const nom = blocs.join(' + ') || 'aucun bloc';
    await poserBlocs(client, blocs);
    const vu = await lire(ids.aOperator2);
    expectEqual(`${nom} : rien de l’argent`, tables(vu), '');
    check(
      `${nom} : ni total, ni marge, ni coût`,
      [vu.finance?.sales, vu.finance?.expenses, vu.finance?.collected, vu.finance?.margin]
        .every((v) => v === null || v === undefined) && vu.cout.count === 0,
      JSON.stringify(vu.finance),
    );
    check(`${nom} : les collectes restent lisibles`, vu.collectes);
  }

  await poserBlocs(client, ['sales']);
  const vendeur = await lire(ids.aOperator2);
  expectEqual(
    'bloc Ventes : ventes, encaissements, relances et carnet',
    tables(vendeur),
    'contacts,payments,receivable_reminders,sale_balances,sales',
  );
  expectEqual('bloc Ventes : son total est juste', vendeur.finance?.sales, complet.finance.sales);
  check(
    'bloc Ventes : dépenses et marge absentes, pas à zéro',
    vendeur.finance?.expenses === null && vendeur.finance?.margin === null,
    JSON.stringify(vendeur.finance),
  );
  expectEqual('bloc Ventes : pas de coût de production', vendeur.cout.count, 0);

  await poserBlocs(client, ['expenses']);
  const acheteur = await lire(ids.aOperator2);
  expectEqual('bloc Dépenses : dépenses et carnet', tables(acheteur), 'contacts,expenses');
  expectEqual('bloc Dépenses : son total est juste', acheteur.finance?.expenses, complet.finance.expenses);
  check(
    'bloc Dépenses : ventes et marge absentes, pas à zéro',
    acheteur.finance?.sales === null && acheteur.finance?.margin === null,
    JSON.stringify(acheteur.finance),
  );

  await poserBlocs(client, ['sales', 'expenses']);
  const comptable = await lire(ids.aOperator2);
  expectEqual('les deux blocs : tout, comme le responsable', tables(comptable), tables(complet));
  expectEqual('et la même marge', comptable.finance?.margin, complet.finance.margin);

  // ===================================================================
  group('Argent : les pièces et les alertes suivent');
  // ===================================================================

  const piece = (type, id) =>
    asUser(client, ids.aOperator2, async () =>
      (await tenter(client, 'select app.can_read_attachment_entry($1, $2, $3) as v', [
        ids.orgA,
        type,
        id,
      ])).rows[0]?.v,
    );
  await poserBlocs(client, ['sales']);
  expectEqual('bloc Ventes : la pièce d’une vente', await piece('sales', vente.id), true);
  expectEqual('mais pas celle d’une dépense', await piece('expenses', ids.expenseA1), false);
  await poserBlocs(client, ['expenses']);
  expectEqual('bloc Dépenses : la pièce d’une dépense', await piece('expenses', ids.expenseA1), true);
  expectEqual('mais pas celle d’une vente', await piece('sales', vente.id), false);

  // Une alerte de créance nomme le client et le montant.
  await client.query(
    `insert into public.notifications
       (organization_id, farm_id, user_id, kind, subject_id, occurred_on, title, body)
     values ($1, $2, $3, 'receivable_overdue', gen_random_uuid(), current_date,
             'Créance essai', 'Client, 50 000')`,
    [ids.orgA, ids.farmA1, ids.aOperator2],
  );
  const alerte = () =>
    asUser(client, ids.aOperator2, async () =>
      (await tenter(client, `select 1 from public.notifications where title = 'Créance essai'`)).count,
    );
  expectEqual('sans bloc Ventes, l’alerte déjà reçue ne se lit plus', await alerte(), 0);
  const active = async () =>
    (
      await client.query(
        `select app.notification_enabled($1, $2, 'receivable_overdue', 'in_app', 'farm_operator') as v`,
        [ids.aOperator2, ids.orgA],
      )
    ).rows[0].v;
  expectEqual('et aucune nouvelle ne se crée', await active(), false);
  await poserBlocs(client, ['sales']);
  expectEqual('avec le bloc, elle se lit', await alerte(), 1);

  // ===================================================================
  group('Abonnement : le responsable le lit, les autres savent s’ils saisissent (#63)');
  // ===================================================================

  const abonnement = (membre) =>
    asUser(client, membre, async () =>
      (await tenter(client, 'select 1 from public.subscriptions where organization_id = $1', [ids.orgA])).count,
    );
  const ferme = (membre) =>
    asUser(client, membre, async () =>
      (await tenter(client, 'select public.entry_locked() as v')).rows[0]?.v,
    );
  expectEqual('le responsable lit l’abonnement', await abonnement(ids.aManager), 1);
  expectEqual('l’équipe Wousson aussi', await abonnement(ids.platform), 1);
  expectEqual('un gestionnaire ne le lit pas', await abonnement(ids.aOperator), 0);
  await client.query(
    `update public.subscriptions set status = 'active', current_period_end = now() + interval '20 days'
      where organization_id = $1`,
    [ids.orgA],
  );
  expectEqual('abonnement en cours : la saisie est ouverte', await ferme(ids.aOperator), false);
  await client.query(
    `update public.subscriptions set status = 'expired', current_period_end = now() - interval '20 days'
      where organization_id = $1`,
    [ids.orgA],
  );
  expectEqual('abonnement échu : le gestionnaire l’apprend', await ferme(ids.aOperator), true);
  expectEqual('qui n’en est pas membre n’en sait rien', await ferme(ids.platform), false);
  await client.query(
    `update public.subscriptions set status = 'active', current_period_end = now() + interval '20 days'
      where organization_id = $1`,
    [ids.orgA],
  );

  // ===================================================================
  group('Membres : on entre par invitation, jamais d’office (#57)');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const inscrire = await tenter(
      client,
      `insert into public.organization_members (organization_id, user_id, role, status)
       values ($1, $2, 'farm_operator', 'active')`,
      [ids.orgA, ids.bManager],
    );
    expectEqual('un responsable n’inscrit pas le compte d’un autre', inscrire.code, REFUS);
    const detourner = await tenter(
      client,
      'update public.organization_members set user_id = $3 where organization_id = $1 and user_id = $2',
      [ids.orgA, ids.aOperator2, ids.bManager],
    );
    expectEqual('ni ne détourne une ligne existante', detourner.code, REFUS);
    const effacer = await tenter(
      client,
      'delete from public.organization_members where organization_id = $1 and user_id = $2',
      [ids.orgA, ids.aOperator2],
    );
    expectEqual('ni n’efface une ligne à la main', effacer.code, REFUS);
    const suspendre = await tenter(
      client,
      `update public.organization_members set status = 'suspended'
        where organization_id = $1 and user_id = $2`,
      [ids.orgA, ids.aOperator2],
    );
    check('il suspend toujours un membre', suspendre.ok && suspendre.count === 1, suspendre.message ?? '');

    // Le même refus, que le compte existe ailleurs ou nulle part (#66, #71).
    const retirer = (id) => tenter(client, 'select public.remove_member($1)', [id]);
    const existe = await retirer(ids.bManager);
    const inconnu = await retirer('99999999-9999-4999-8999-999999999999');
    check(
      'retirer un compte étranger ne dit pas s’il existe',
      !existe.ok && existe.code === inconnu.code && existe.message === inconnu.message,
      `${existe.message} / ${inconnu.message}`,
    );
  });

  await client.query('rollback to savepoint suite_argent');
  await client.query('release savepoint suite_argent');
}
