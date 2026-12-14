// Un paiement encaissé par Paddle est toujours réglé (ADR-054, 12 décembre 2026).
//
// Scénarios : une intention abandonnée puis encaissée se règle quand même ;
// une transaction ne se règle qu'une fois ; un essai du fournisseur ne relie
// rien ; l'ordre des webhooks ne change pas le résultat ; un essai échu
// verrouille, piloté ou non ; une intention ouverte chez le fournisseur ne
// s'abandonne plus.
//
// Tout tourne sous un point de sauvegarde annulé.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const INVALID = '22023';

async function tenter(client, sql, params = []) {
  await client.query('savepoint essai_paddle_reglement');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint essai_paddle_reglement');
    return { ok: true, value: result.rows[0]?.r };
  } catch (error) {
    await client.query('rollback to savepoint essai_paddle_reglement');
    await client.query('release savepoint essai_paddle_reglement');
    return { ok: false, code: error.code, message: error.message };
  }
}

const dans = (jours) => new Date(Date.now() + jours * 86_400_000);

const plusUnMois = async (client, date) =>
  (await client.query("select ($1::timestamptz + interval '1 month') as d", [date])).rows[0].d;

const ouvrir = (client, periode = 'month') =>
  asUser(client, ids.bManager, () =>
    tenter(
      client,
      `select public.start_subscription_checkout('standard', 'paddle', null, $1) as r`,
      [periode],
    ),
  );

const regler = (client, evenement, reference, transaction, fin, abonnement, montant = 26.4) =>
  tenter(
    client,
    `select public.settle_subscription_payment(
              'paddle', $1, $2, $3, $4, 'EUR', '{}'::jsonb, $5, $6) as r`,
    [evenement, reference, transaction, montant, fin, abonnement],
  );

const synchroniser = (client, evenement, statut, reference = null, abonnement = 'sub_pdl_1') =>
  tenter(
    client,
    `select public.sync_provider_subscription(
              'paddle', $1, $2, $3, $4, 'ctm_1', false, null, null, '{}'::jsonb) as r`,
    [evenement, abonnement, statut, reference],
  );

const etat = async (client) =>
  (
    await client.query(
      `select status, current_period_start, current_period_end,
              provider_subscription_id
         from public.subscriptions where organization_id = $1`,
      [ids.orgB],
    )
  ).rows[0] ?? null;

const paiement = async (client, reference) =>
  (
    await client.query(
      `select status, provider_payment_id, failure_reason
         from public.subscription_payments where reference = $1`,
      [reference],
    )
  ).rows[0];

const verrouillee = async (client) =>
  (await client.query('select app.organization_write_locked($1) as v', [ids.orgB])).rows[0].v;

async function poserEssai(client, { jours, abonnement = null }) {
  await client.query('delete from public.subscription_payments where organization_id = $1', [ids.orgB]);
  await client.query('delete from public.subscriptions where organization_id = $1', [ids.orgB]);
  await client.query(
    `insert into public.subscriptions
       (organization_id, plan_id, status, current_period_start,
        current_period_end, trial_ends_at, provider, provider_subscription_id)
     select $1, p.id, 'trialing', now() - interval '14 days', $2, $2,
            case when $3::text is null then 'manual' else 'paddle' end, $3
       from public.plans p where p.code = 'standard'`,
    [ids.orgB, dans(jours), abonnement],
  );
}

export async function run(client) {
  await client.query('savepoint suite_paddle_reglement');

  await client.query(
    `update public.payment_providers set is_client_selectable = true where code = 'paddle'`,
  );
  await client.query('delete from public.subscription_payments where organization_id = $1', [ids.orgB]);
  await client.query('delete from public.subscriptions where organization_id = $1', [ids.orgB]);

  // ===================================================================
  group('Paddle : une intention abandonnée puis encaissée se règle quand même');
  // ===================================================================

  await poserEssai(client, { jours: -7 });
  const premiere = await ouvrir(client);
  const reference = premiere.value?.reference;
  check('l’intention s’ouvre', premiere.ok, premiere.message ?? '');

  // La transaction est ouverte chez Paddle : le client ne peut plus l'abandonner.
  await client.query(
    `update public.subscription_payments set provider_payment_id = 'txn_pdl_1' where reference = $1`,
    [reference],
  );
  const abandon = await asUser(client, ids.bManager, () =>
    tenter(client, 'select public.cancel_subscription_checkout($1) as r', [reference]),
  );
  check(
    'une intention ouverte chez le fournisseur ne s’abandonne pas',
    !abandon.ok && abandon.code === INVALID && /fournisseur/.test(abandon.message),
    abandon.message ?? 'acceptée',
  );
  expectEqual('elle reste ouverte', (await paiement(client, reference)).status, 'pending');

  // Mais une annulation déjà là (ancienne version, autre chemin) ne ferme pas la porte.
  await client.query(`update public.subscription_payments set status = 'cancelled' where reference = $1`, [reference]);

  const finPaddle = dans(30);
  const regle = await regler(client, 'evt_pdl_1', reference, 'txn_pdl_1', finPaddle, 'sub_pdl_1');
  check('l’encaissement règle l’intention annulée', regle.value?.applied === true, regle.value?.reason ?? regle.message ?? '');
  expectEqual('réglée', (await paiement(client, reference)).status, 'succeeded');

  const apres = await etat(client);
  expectEqual('abonnement actif', apres?.status, 'active');
  expectEqual('relié à Paddle', apres?.provider_subscription_id, 'sub_pdl_1');
  expectEqual(
    'fin de période = celle de Paddle, l’essai échu ne compte pas',
    apres?.current_period_end?.getTime(),
    finPaddle.getTime(),
  );
  check('plus de verrou', !(await verrouillee(client)));

  const { rows: evenements } = await client.query(
    `select event_type, payload ->> 'previous_status' as avant
       from public.subscription_events
      where provider = 'paddle' and provider_event_id = 'evt_pdl_1'`,
  );
  expectEqual('journalisé', evenements[0]?.event_type, 'payment_succeeded');
  expectEqual('avec l’état d’avant', evenements[0]?.avant, 'cancelled');

  // Idempotence : même événement, même transaction sous un autre événement.
  const rejoue = await regler(client, 'evt_pdl_1', reference, 'txn_pdl_1', finPaddle, 'sub_pdl_1');
  expectEqual('même événement : ignoré', rejoue.value?.reason, 'already_applied');
  const doublon = await regler(client, 'evt_pdl_1b', reference, 'txn_pdl_1', dans(60), 'sub_pdl_1');
  expectEqual('autre événement, même intention : ignoré', doublon.value?.reason, 'already_settled');
  expectEqual(
    'la période n’a pas doublé',
    (await etat(client))?.current_period_end?.getTime(),
    finPaddle.getTime(),
  );

  // ===================================================================
  group('Paddle : un abonnement en essai chez Paddle ne relie ni n’annule rien');
  // ===================================================================

  await poserEssai(client, { jours: 5 });
  await client.query('delete from public.subscription_payments where organization_id = $1', [ids.orgB]);
  const essaiRef = (await ouvrir(client)).value?.reference;
  const essaiPdl = await synchroniser(client, 'evt_pdl_2', 'trialing', essaiRef, 'sub_pdl_2');
  expectEqual('ignoré', essaiPdl.value?.reason, 'provider_trial_ignored');
  const essaiEtat = await etat(client);
  expectEqual('toujours l’essai de Wousson', essaiEtat?.status, 'trialing');
  expectEqual('rien de relié', essaiEtat?.provider_subscription_id, null);
  expectEqual('intention intacte', (await paiement(client, essaiRef)).status, 'pending');

  // ===================================================================
  group('Paddle : l’ordre des webhooks ne change rien');
  // ===================================================================

  // subscription.created (active) AVANT transaction.completed.
  const finA = dans(30);
  const creeeAvant = await synchroniser(client, 'evt_pdl_3', 'active', essaiRef, 'sub_pdl_2');
  check('l’abonnement se relie', creeeAvant.value?.applied === true, creeeAvant.value?.reason ?? creeeAvant.message ?? '');
  const entre = await etat(client);
  expectEqual('sans encaissement, il reste en essai', entre?.status, 'trialing');
  expectEqual('relié', entre?.provider_subscription_id, 'sub_pdl_2');

  const reglement = await regler(client, 'evt_pdl_4', essaiRef, 'txn_pdl_2', finA, 'sub_pdl_2');
  check('puis l’encaissement règle', reglement.value?.applied === true, reglement.value?.reason ?? reglement.message ?? '');
  const finalA = await etat(client);
  expectEqual('actif', finalA?.status, 'active');
  expectEqual(
    'fin = fin d’essai + un mois, pas la période de Paddle (ADR-061)',
    finalA?.current_period_end?.getTime(),
    (await plusUnMois(client, entre.current_period_end)).getTime(),
  );

  // transaction.completed AVANT subscription.created.
  await poserEssai(client, { jours: 5 });
  const finB0 = (await etat(client)).current_period_end;
  await client.query('delete from public.subscription_payments where organization_id = $1', [ids.orgB]);
  const refB = (await ouvrir(client)).value?.reference;
  const finB = dans(31);
  const dabord = await regler(client, 'evt_pdl_5', refB, 'txn_pdl_3', finB, 'sub_pdl_3');
  check('l’encaissement seul règle et relie', dabord.value?.applied === true, dabord.value?.reason ?? dabord.message ?? '');
  const puis = await synchroniser(client, 'evt_pdl_6', 'active', refB, 'sub_pdl_3');
  check('l’état arrive ensuite sans rien défaire', puis.ok, puis.message ?? '');
  const finalB = await etat(client);
  expectEqual('actif', finalB?.status, 'active');
  expectEqual(
    'même période, décalée sur la fin d’essai',
    finalB?.current_period_end?.getTime(),
    (await plusUnMois(client, finB0)).getTime(),
  );

  // ===================================================================
  group('Payer pendant l’essai ne fait rien perdre (ADR-061)');
  // ===================================================================

  await poserEssai(client, { jours: 12 });
  const finEssai = (await etat(client)).current_period_end;
  const refEssai = (await ouvrir(client)).value?.reference;
  // Paddle facture du jour du paiement à un mois plus tard : la base l'ignore.
  const finDePaddle = await plusUnMois(client, new Date());
  const tot = await regler(client, 'evt_pdl_61', refEssai, 'txn_pdl_61', finDePaddle, 'sub_pdl_61');
  check('payé pendant l’essai : réglé', tot.value?.applied === true, tot.value?.reason ?? tot.message ?? '');

  const paye = await etat(client);
  expectEqual('actif', paye?.status, 'active');
  expectEqual('la période payée commence à la fin de l’essai', paye?.current_period_start?.getTime(), finEssai.getTime());
  expectEqual(
    'elle finit un mois plus tard',
    paye?.current_period_end?.getTime(),
    (await plusUnMois(client, finEssai)).getTime(),
  );
  check('l’accès reste complet pendant le reste de l’essai', !(await verrouillee(client)));

  const rejeu = await regler(client, 'evt_pdl_61', refEssai, 'txn_pdl_61', finDePaddle, 'sub_pdl_61');
  expectEqual('même événement : ignoré', rejeu.value?.reason, 'already_applied');
  const autre = await regler(client, 'evt_pdl_61b', refEssai, 'txn_pdl_61', finDePaddle, 'sub_pdl_61');
  expectEqual('autre événement, même transaction : ignoré', autre.value?.reason, 'already_settled');
  expectEqual(
    'la période n’a ni doublé ni bougé',
    (await etat(client))?.current_period_end?.getTime(),
    paye?.current_period_end?.getTime(),
  );

  const { rows: activ } = await client.query(
    `select payload ->> 'trial_kept' as garde from public.subscription_events
      where organization_id = $1 and event_type in ('activated', 'renewed')
        and payload ->> 'trial_kept' = 'true'`,
    [ids.orgB],
  );
  expectEqual('l’événement dit que l’essai est gardé', activ[0]?.garde, 'true');

  // Deux périodes payées pendant l'essai : rembourser l'une ne retire que la
  // sienne. (Le checkout refuse un second paiement ; on pose l'état que deux
  // règlements donneraient.)
  await client.query(
    `insert into public.subscription_payments
       (organization_id, subscription_id, plan_id, provider, reference,
        payment_type, status, amount, currency, billing_interval,
        provider_payment_id, expires_at, settled_at)
     select organization_id, subscription_id, plan_id, provider,
            app.new_payment_reference(), payment_type, 'succeeded', amount,
            currency, billing_interval, 'txn_pdl_61b', expires_at, now()
       from public.subscription_payments where provider_payment_id = 'txn_pdl_61'`,
  );
  await client.query(
    `update public.subscriptions
        set current_period_end = current_period_end + interval '1 month'
      where organization_id = $1`,
    [ids.orgB],
  );
  const premierRemb = await tenter(
    client,
    `select public.refund_subscription_payment(
              'paddle', 'evt_pdl_61r0', null, null, '{}'::jsonb, 'txn_pdl_61') as r`,
  );
  check('premier remboursement total accepté', premierRemb.ok && premierRemb.value?.applied === true, premierRemb.message ?? '');
  const reste = await etat(client);
  expectEqual('l’autre période reste payée : toujours actif', reste?.status, 'active');
  expectEqual(
    'une seule période retirée',
    reste?.current_period_end?.getTime(),
    paye?.current_period_end?.getTime(),
  );
  expectEqual('début inchangé', reste?.current_period_start?.getTime(), finEssai.getTime());

  // Remboursé en entier avant la fin de l'essai : le client retrouve son essai.
  const remb = await tenter(
    client,
    `select public.refund_subscription_payment(
              'paddle', 'evt_pdl_61r', null, null, '{}'::jsonb, 'txn_pdl_61b') as r`,
  );
  check('remboursement total accepté', remb.ok && remb.value?.applied === true, remb.message ?? '');
  const rendu = await etat(client);
  expectEqual('retour à l’essai', rendu?.status, 'trialing');
  expectEqual('jusqu’à la date d’origine', rendu?.current_period_end?.getTime(), finEssai.getTime());
  check('toujours ouvert', !(await verrouillee(client)));

  // Payé APRÈS l'essai : la période commence au paiement, comme avant.
  await poserEssai(client, { jours: -2 });
  const refApres = (await ouvrir(client)).value?.reference;
  const finApres = await plusUnMois(client, new Date());
  const apresEssai = await regler(client, 'evt_pdl_62', refApres, 'txn_pdl_62', finApres, 'sub_pdl_62');
  check('payé après l’essai : réglé', apresEssai.value?.applied === true, apresEssai.value?.reason ?? '');
  const e2 = await etat(client);
  expectEqual('fin = celle de Paddle', e2?.current_period_end?.getTime(), finApres.getTime());
  check('début passé : la période a commencé', e2?.current_period_start.getTime() <= Date.now() + 1000);

  // ===================================================================
  group('Rembourser un ancien règlement ne coupe pas un client à jour');
  // ===================================================================

  // Deux règlements : le mois passé (A) et le mois en cours (B). Les
  // périodes sont celles que le journal a notées.
  await client.query('savepoint remboursements');
  const poserDeuxMois = async (debutA, finA, debutB, finB) => {
    await client.query('delete from public.subscription_events where organization_id = $1', [ids.orgB]);
    await client.query('delete from public.subscription_payments where organization_id = $1', [ids.orgB]);
    for (const [ref, debut, fin] of [['WSN-RMBAAA', debutA, finA], ['WSN-RMBBBB', debutB, finB]]) {
      const { rows } = await client.query(
        `insert into public.subscription_payments
           (organization_id, plan_id, provider, reference, amount, currency,
            billing_interval, status, settled_at, expires_at)
         select $1, pl.id, 'paddle', $2, 26.4, 'EUR', 'month', 'succeeded', $3, $3
           from public.plans pl where pl.code = 'standard' returning id`,
        [ids.orgB, ref, debut],
      );
      await client.query(
        `insert into public.subscription_events
           (organization_id, event_type, provider, provider_event_id, payment_id, payload)
         values ($1, 'renewed', 'paddle', $2, $3,
                 jsonb_build_object('period_start', $4::timestamptz, 'period_end', $5::timestamptz))`,
        [ids.orgB, `evt_${ref}`, rows[0].id, debut, fin],
      );
    }
    await client.query(
      `update public.subscriptions
          set status = 'active', current_period_start = $2, current_period_end = $3,
              provider = 'paddle', provider_subscription_id = 'sub_rmb'
        where organization_id = $1`,
      [ids.orgB, debutB, finB],
    );
  };
  const rembourser = (evenement, reference) =>
    tenter(
      client,
      `select public.refund_subscription_payment('paddle', $1, $2, 26.4, '{}'::jsonb) as r`,
      [evenement, reference],
    );

  const finEnCours = dans(20);
  await poserDeuxMois(dans(-40), dans(-10), dans(-10), finEnCours);
  const ancien = await rembourser('evt_rmb_1', 'WSN-RMBAAA');
  check('le remboursement du mois passé est consigné', ancien.value?.full_refund === true, ancien.message ?? '');
  expectEqual(
    'et la période en cours ne bouge pas',
    (await etat(client))?.current_period_end?.getTime(),
    finEnCours.getTime(),
  );
  check('le client à jour garde la saisie', !(await verrouillee(client)));
  expectEqual('le règlement du mois passé est marqué remboursé', (await paiement(client, 'WSN-RMBAAA'))?.status, 'refunded');

  // Rembourser ensuite le mois en cours, dernier restant, arrête l'accès.
  await rembourser('evt_rmb_2', 'WSN-RMBBBB');
  check(
    'rembourser le mois en cours ramène la période à maintenant',
    (await etat(client)).current_period_end.getTime() <= Date.now() + 1000,
  );

  // Payé en avance : deux périodes à venir, une seule remboursée.
  await poserDeuxMois(dans(-10), dans(20), dans(20), dans(50));
  await rembourser('evt_rmb_3', 'WSN-RMBBBB');
  const joursRestants = ((await etat(client)).current_period_end.getTime() - Date.now()) / 86_400_000;
  check('rembourser le mois d’avance ne retire que lui', joursRestants > 19.9 && joursRestants < 20.1, `${joursRestants.toFixed(2)} jours`);

  await client.query('rollback to savepoint remboursements');
  await client.query('release savepoint remboursements');

  // ===================================================================
  group('Paddle : un essai échu verrouille, piloté ou non');
  // ===================================================================

  await poserEssai(client, { jours: -1 });
  check('essai Wousson échu : verrouillé', await verrouillee(client));
  await poserEssai(client, { jours: -1, abonnement: 'sub_pdl_9' });
  check('essai échu relié à Paddle : verrouillé aussi', await verrouillee(client));
  await poserEssai(client, { jours: -3, abonnement: 'sub_pdl_9' });
  check('même à J+3 : pas de grâce pour un essai', await verrouillee(client));
  await poserEssai(client, { jours: 3, abonnement: 'sub_pdl_9' });
  check('essai en cours : ouvert', !(await verrouillee(client)));

  // L'abonnement actif et l'impayé gardent leurs sept jours.
  await client.query(
    `update public.subscriptions set status = 'active', current_period_end = now() - interval '3 days'
      where organization_id = $1`,
    [ids.orgB],
  );
  check('actif piloté à J+3 : grâce', !(await verrouillee(client)));
  await client.query(
    `update public.subscriptions set current_period_end = now() - interval '8 days'
      where organization_id = $1`,
    [ids.orgB],
  );
  check('actif piloté à J+8 : verrouillé', await verrouillee(client));

  // ===================================================================
  group('Paddle : l’essai ne se relie plus, le paiement suivant reste possible');
  // ===================================================================

  // Un essai que l'ancienne version avait relié ne bloque plus un nouveau paiement.
  await poserEssai(client, { jours: -7, abonnement: 'sub_pdl_9' });
  const reprise = await ouvrir(client);
  check('un essai échu, même relié, peut payer', reprise.ok, reprise.message ?? '');

  await client.query('rollback to savepoint suite_paddle_reglement');
  await client.query('release savepoint suite_paddle_reglement');
}
