// Demander ses chiffres (ADR-065) : comprendre, résoudre la période, répondre.
// Sans réseau ni base : `whatsapp_figures` est simulée avec des chiffres
// dont le résultat attendu est calculé à la main.
//
//   cd supabase/tests && npm run test:functions

import {
  answerQuestion,
  type FarmFigures,
  isQuestion,
  previousPeriod,
  type Question,
  understand,
} from './ask.ts';
import type { Locale } from './texts.ts';

function egal<T>(obtenu: T, attendu: T, message: string): void {
  if (JSON.stringify(obtenu) !== JSON.stringify(attendu)) {
    throw new Error(`${message} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

function vrai(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

/** Les espaces insécables du français deviennent des espaces, pour comparer. */
const plat = (s: string) => s.replace(/[  ]/g, ' ');

const TODAY = '2026-12-15'; // un mardi
const FERMES = [{ id: 'f1', name: 'Nord' }, { id: 'f2', name: 'Sud' }];
const UNE = [{ id: 'f1', name: 'Nord' }];

function question(text: string, locale: Locale = 'fr', today = TODAY, farms = FERMES): Question {
  const u = understand(text, { today, farms, locale });
  if (u.kind !== 'question') throw new Error(`« ${text} » : ${u.kind}`);
  return u.question;
}

const periode = (text: string, locale: Locale = 'fr', today = TODAY) => {
  const q = question(text, locale, today);
  return [q.period.from, q.period.to];
};

// ---------------------------------------------------------------------
// Une question, pas une saisie
// ---------------------------------------------------------------------

Deno.test('question ou saisie', () => {
  for (const q of ['combien d’œufs hier ?', 'quel est le taux de ponte', 'how many eggs this week', 'what is the laying rate', 'œufs cette semaine ?', 'cette semaine par rapport à la semaine dernière']) {
    vrai(isQuestion(q, q.match(/how|what/) ? 'en' : 'fr', false), q);
  }
  vrai(!isQuestion('240 œufs ?', 'fr', true), 'une saisie avec ? reste une saisie');
  vrai(!isQuestion('240 œufs au total', 'fr', true), '« total » est un mot de saisie');
  vrai(!isQuestion('hier 8 alvéoles 2 morts', 'fr', true), 'saisie');
  vrai(!isQuestion('240 eggs 5 broken', 'en', true), 'saisie anglaise');
});

// ---------------------------------------------------------------------
// Les intentions, en français et en anglais, écrites ou dictées
// ---------------------------------------------------------------------

Deno.test('intentions : chacune en français et en anglais, texte et vocal transcrit', () => {
  const cas: [string, Locale, string][] = [
    ['combien d’œufs cette semaine ?', 'fr', 'eggs'],
    ['combien d oeufs on a ramassé cette semaine', 'fr', 'eggs'],
    ['how many eggs this week?', 'en', 'eggs'],
    ['how many eggs did we collect this week', 'en', 'eggs'],
    ['combien de cassés le mois dernier ?', 'fr', 'broken'],
    ['combien d œufs cassés le mois dernier', 'fr', 'broken'],
    ['broken eggs last month?', 'en', 'broken'],
    ['how many cracked eggs last month', 'en', 'broken'],
    ['combien de pondeuses mortes cette semaine ?', 'fr', 'deaths'],
    ['quelle mortalité cette semaine', 'fr', 'deaths'],
    ['how many layers died this week?', 'en', 'deaths'],
    ['what was the mortality this week', 'en', 'deaths'],
    ['combien de pondeuses ?', 'fr', 'layers'],
    ['quel est mon effectif', 'fr', 'layers'],
    ['how many layers do I have?', 'en', 'layers'],
    ['how many hens', 'en', 'layers'],
    ['taux de ponte hier ?', 'fr', 'rate'],
    ['quel taux de ponte hier', 'fr', 'rate'],
    ['laying rate yesterday?', 'en', 'rate'],
    ['what was the laying rate yesterday', 'en', 'rate'],
  ];
  for (const [text, locale, intent] of cas) egal(question(text, locale).intent, intent, text);
});

Deno.test('hors liste, ambiguë, date future, période impossible', () => {
  const k = (text: string, locale: Locale = 'fr') => understand(text, { today: TODAY, farms: FERMES, locale }).kind;
  egal(k('combien j’ai vendu d’œufs ?'), 'outOfScope', 'ventes');
  egal(k('quel est mon bénéfice ce mois-ci ?'), 'outOfScope', 'argent');
  egal(k('how much feed is left?', 'en'), 'outOfScope', 'aliment');
  egal(k('how many sales this week', 'en'), 'outOfScope', 'ventes en anglais');
  egal(k('combien ?'), 'ambiguous', 'combien seul');
  egal(k('what about this week?', 'en'), 'ambiguous', 'sans intention');
  egal(k('combien d’œufs le 20/12 ?'), 'futureDate', 'date future');
  egal(k('combien d’œufs le 31/02 ?'), 'invalidDate', 'date impossible');
  egal(k('combien d’œufs les 400 derniers jours ?'), 'invalidDate', 'plus de 366 jours');
});

// ---------------------------------------------------------------------
// Les périodes : semaine du lundi, passages de mois et d'année
// ---------------------------------------------------------------------

Deno.test('périodes en français, le mardi 15 décembre 2026', () => {
  egal(periode('combien d’œufs aujourd’hui'), [TODAY, TODAY], 'aujourd’hui');
  egal(periode('combien d’œufs hier'), ['2026-12-14', '2026-12-14'], 'hier');
  egal(periode('combien d’œufs avant-hier'), ['2026-12-13', '2026-12-13'], 'avant-hier');
  egal(periode('combien d’œufs cette semaine'), ['2026-12-14', TODAY], 'cette semaine, du lundi');
  egal(periode('combien d’œufs la semaine dernière'), ['2026-12-07', '2026-12-13'], 'la semaine dernière');
  egal(periode('combien d’œufs ce mois-ci'), ['2026-12-01', TODAY], 'ce mois-ci');
  egal(periode('combien d’œufs le mois dernier'), ['2026-11-01', '2026-11-30'], 'le mois dernier');
  egal(periode('combien d’œufs les 7 derniers jours'), ['2026-12-09', TODAY], '7 derniers jours');
  egal(periode('combien d’œufs les sept derniers jours'), ['2026-12-09', TODAY], 'en lettres');
  egal(periode('combien d’œufs le 12 décembre'), ['2026-12-12', '2026-12-12'], 'date en lettres');
  egal(periode('combien d’œufs le 12/12'), ['2026-12-12', '2026-12-12'], 'date en chiffres');
  egal(periode('combien d’œufs le 3/11/2026'), ['2026-11-03', '2026-11-03'], 'date avec l’année');
  const sans = question('combien d’œufs ?');
  egal([sans.period.from, sans.period.to, sans.defaulted], [TODAY, TODAY, true], 'sans période : aujourd’hui');
});

Deno.test('périodes en anglais', () => {
  egal(periode('how many eggs today', 'en'), [TODAY, TODAY], 'today');
  egal(periode('how many eggs yesterday', 'en'), ['2026-12-14', '2026-12-14'], 'yesterday');
  egal(periode('how many eggs the day before yesterday', 'en'), ['2026-12-13', '2026-12-13'], 'day before yesterday');
  egal(periode('how many eggs this week', 'en'), ['2026-12-14', TODAY], 'this week');
  egal(periode('how many eggs last week', 'en'), ['2026-12-07', '2026-12-13'], 'last week');
  egal(periode('how many eggs this month', 'en'), ['2026-12-01', TODAY], 'this month');
  egal(periode('how many eggs last month', 'en'), ['2026-11-01', '2026-11-30'], 'last month');
  egal(periode('how many eggs in the last 30 days', 'en'), ['2026-11-16', TODAY], 'last 30 days');
  egal(periode('how many eggs on December 12', 'en'), ['2026-12-12', '2026-12-12'], 'December 12');
  egal(periode('how many eggs on the 12th', 'en'), ['2026-12-12', '2026-12-12'], 'the 12th');
});

Deno.test('périodes : passage de mois et d’année, le vendredi 1er janvier 2027', () => {
  const J = '2027-01-01';
  egal(periode('combien d’œufs hier', 'fr', J), ['2026-12-31', '2026-12-31'], 'hier, l’an dernier');
  egal(periode('combien d’œufs cette semaine', 'fr', J), ['2026-12-28', J], 'la semaine commence lundi 28');
  egal(periode('combien d’œufs la semaine dernière', 'fr', J), ['2026-12-21', '2026-12-27'], 'semaine dernière');
  egal(periode('combien d’œufs le mois dernier', 'fr', J), ['2026-12-01', '2026-12-31'], 'mois dernier, l’an dernier');
  egal(periode('how many eggs this month', 'en', J), [J, J], 'premier jour du mois');
  egal(periode('combien d’œufs les 3 derniers jours', 'fr', J), ['2026-12-30', J], 'à cheval sur deux années');
});

Deno.test('comparaison : le même nombre de jours dans la période d’avant', () => {
  const p = (text: string, today = TODAY) => {
    const q = question(text, 'fr', today);
    return q.previous ? [q.previous.from, q.previous.to] : null;
  };
  egal(p('œufs cette semaine par rapport à la semaine dernière'), ['2026-12-07', '2026-12-08'], 'lundi-mardi contre lundi-mardi');
  egal(p('œufs ce mois-ci par rapport au mois dernier'), ['2026-11-01', '2026-11-15'], 'les 15 premiers jours');
  egal(p('œufs les 7 derniers jours comparé aux 7 précédents'), ['2026-12-02', '2026-12-08'], '7 jours contre 7');
  egal(p('œufs hier par rapport à avant-hier'), ['2026-12-13', '2026-12-13'], 'hier contre avant-hier');
  egal(p('œufs le mois dernier par rapport au mois d’avant'), ['2026-10-01', '2026-10-31'], 'mois complet');
  egal(p('œufs ce mois-ci par rapport au mois dernier', '2026-03-31'), ['2026-02-01', '2026-02-28'], 'février plus court');
  egal(previousPeriod({ kind: 'thisMonth', from: '2026-03-01', to: '2026-03-30' }).to, '2026-02-28', 'coupé à la fin du mois');
  egal(question('how many eggs this week compared to last week', 'en').previous?.from, '2026-12-07', 'en anglais');
  egal(question('combien de pondeuses par rapport au mois dernier').previous, null, 'l’effectif ne se compare pas');
});

// ---------------------------------------------------------------------
// Les réponses, comparées à un calcul fait à la main
// ---------------------------------------------------------------------

const ligne = (over: Partial<FarmFigures> & Pick<FarmFigures, 'farmId' | 'farmName'>): FarmFigures => ({
  eggs: 0, broken: 0, collectionDays: 0, layerDays: 0, layerDeaths: 0, layerCullings: 0, layersAtEnd: 0, hasLayers: true, ...over,
});

/**
 * Cette semaine (lun. 14, mar. 15) : Nord 1 800 œufs sur 2 jours, 2 000
 * pondeuses-jours, 30 cassés, 3 mortes, 10 réformées, 990 à la fin ; Sud
 * 900 œufs sur 1 jour, 1 100 pondeuses-jours, 15 cassés, 1 100 à la fin.
 * Semaine d'avant, mêmes jours : Nord 1 500, Sud 900.
 */
const DONNEES: Record<string, FarmFigures[]> = {
  '2026-12-14..2026-12-15': [
    ligne({ farmId: 'f1', farmName: 'Nord', eggs: 1800, broken: 30, collectionDays: 2, layerDays: 2000, layerDeaths: 3, layerCullings: 10, layersAtEnd: 990 }),
    ligne({ farmId: 'f2', farmName: 'Sud', eggs: 900, broken: 15, collectionDays: 1, layerDays: 1100, layersAtEnd: 1100 }),
  ],
  '2026-12-07..2026-12-08': [
    ligne({ farmId: 'f1', farmName: 'Nord', eggs: 1500, collectionDays: 2, layerDays: 2000 }),
    ligne({ farmId: 'f2', farmName: 'Sud', eggs: 900, collectionDays: 2, layerDays: 2200 }),
  ],
};

function banc(donnees: Record<string, FarmFigures[]> = DONNEES) {
  const appels: string[] = [];
  const logs: Record<string, unknown>[] = [];
  return {
    appels,
    logs,
    ports: {
      figures: (from: string, to: string) => {
        appels.push(`${from}..${to}`);
        return Promise.resolve(donnees[`${from}..${to}`] ?? []);
      },
      now: () => 0,
      log: (d: Record<string, unknown>) => logs.push(d),
    },
  };
}

const demander = async (text: string, locale: Locale = 'fr', b = banc(), farms = FERMES) =>
  plat(await answerQuestion(text, { today: TODAY, farms, locale }, b.ports));

Deno.test('réponse : les œufs, total et par ferme, avec les jours sans collecte', async () => {
  egal(
    await demander('combien d’œufs cette semaine ?'),
    'Cette semaine (du lun. 14 au mar. 15 déc.) : 2 700 œufs collectés (90 alvéoles et 0 à l’unité).\n' +
      '• Nord : 1 800\n• Sud : 900\nJours sans collecte : Sud 1.',
    'fr',
  );
  egal(
    await demander('how many eggs this week?', 'en'),
    'This week (Mon 14 to Tue 15 Dec): 2,700 eggs collected (90 trays and 0 loose).\n' +
      '• Nord: 1,800\n• Sud: 900\nDays without a collection: Sud 1.',
    'en',
  );
});

Deno.test('réponse : une ferme citée limite la réponse', async () => {
  egal(
    await demander('combien d’œufs à Sud cette semaine ?'),
    'Cette semaine (du lun. 14 au mar. 15 déc.) : 900 œufs collectés (30 alvéoles et 0 à l’unité).\nAucune collecte saisie 1 jour sur 2.',
    'Sud seule',
  );
});

Deno.test('réponse : cassés, mortalité, effectif, taux', async () => {
  egal(
    (await demander('combien de cassés cette semaine ?')).split('\n')[0],
    'Cette semaine (du lun. 14 au mar. 15 déc.) : 45 œufs cassés, soit 1,7 % des 2 700 collectés.',
    'cassés : 45 / 2 700',
  );
  egal(
    (await demander('combien de pondeuses mortes cette semaine ?')).split('\n')[0],
    'Cette semaine (du lun. 14 au mar. 15 déc.) : 3 pondeuses mortes, 10 réformées.',
    'mortalité et réformes',
  );
  egal(
    (await demander('taux de ponte cette semaine ?')).split('\n').slice(0, 3),
    ['Cette semaine (du lun. 14 au mar. 15 déc.) : taux de ponte 87,1 %.', '• Nord : 90,0 %', '• Sud : 81,8 %'],
    'taux : 2 700 / 3 100 pondeuses-jours',
  );
  egal(
    (await demander('laying rate this week?', 'en')).split('\n')[0],
    'This week (Mon 14 to Tue 15 Dec): laying rate 87.1%.',
    'en',
  );
});

Deno.test('réponse : l’effectif, aujourd’hui', async () => {
  const b = banc({ '2026-12-15..2026-12-15': DONNEES['2026-12-14..2026-12-15'] });
  egal(
    (await demander('combien de pondeuses ?', 'fr', b)).split('\n')[0],
    'Pondeuses présentes aujourd’hui (mar. 15 déc.) : 2 090.',
    'fr',
  );
  egal(
    (await demander('how many layers do I have?', 'en', b)).split('\n')[0],
    'Layers present today (Tue 15 Dec): 2,090.',
    'en',
  );
});

Deno.test('réponse : la comparaison, deux périodes et l’écart', async () => {
  egal(
    (await demander('œufs cette semaine par rapport à la semaine dernière')).split('\n').filter((l) => !l.startsWith('•')),
    [
      'Cette semaine (du lun. 14 au mar. 15 déc.) : 2 700 œufs collectés (90 alvéoles et 0 à l’unité).',
      'Période précédente (du lun. 7 au mar. 8 déc.) : 2 400 œufs collectés (80 alvéoles et 0 à l’unité).',
      'Écart : +300 (+12,5 %).',
      'Jours sans collecte : Sud 1.',
    ],
    'fr',
  );
  egal(
    (await demander('eggs this week compared to last week', 'en')).split('\n').filter((l) => l.startsWith('Diff')),
    ['Difference: +300 (+12.5%).'],
    'en',
  );
  egal(
    (await demander('taux de ponte cette semaine par rapport à la semaine dernière')).split('\n').filter((l) => l.startsWith('Écart')),
    ['Écart : +30,0 points.'],
    'taux : 87,1 % contre 2 400 / 4 200 = 57,1 %',
  );
});

Deno.test('organisation sans pondeuses déclarées : le dire, jamais 0 %', async () => {
  const sans = { '2026-12-15..2026-12-15': [ligne({ farmId: 'f1', farmName: 'Nord', eggs: 300, collectionDays: 1, hasLayers: false })] };
  const taux = await demander('taux de ponte aujourd’hui ?', 'fr', banc(sans), UNE);
  egal(taux, 'Aucune pondeuse n’est déclarée sur cette ferme. Déclarez-les dans l’application, onglet Cheptel, pour obtenir l’effectif et le taux de ponte.', 'taux');
  vrai(!taux.includes('%'), 'pas de pourcentage');
  egal((await demander('combien de pondeuses ?', 'fr', banc(sans), UNE)), taux, 'effectif');
  vrai((await demander('laying rate today?', 'en', banc(sans), UNE)).startsWith('No layers are declared on this farm.'), 'en');
  egal(
    (await demander('combien d’œufs aujourd’hui ?', 'fr', banc(sans), UNE)).split('\n')[0],
    'Aujourd’hui (mar. 15 déc.) : 300 œufs collectés (10 alvéoles et 0 à l’unité).',
    'les œufs, eux, se comptent',
  );
});

Deno.test('organisation sans données : zéro, et les jours sans collecte', async () => {
  const vide = { '2026-12-14..2026-12-14': [ligne({ farmId: 'f1', farmName: 'Nord' })] };
  egal(
    await demander('combien d’œufs hier ?', 'fr', banc(vide), UNE),
    'Hier (lun. 14 déc.) : aucun œuf collecté.\nAucune collecte saisie hier.',
    'fr',
  );
  egal(
    await demander('how many eggs yesterday?', 'en', banc(vide), UNE),
    'Yesterday (Mon 14 Dec): no eggs collected.\nNo collection recorded yesterday.',
    'en',
  );
  egal(await demander('combien d’œufs hier ?', 'fr', banc({}), []), 'Aucune ferme ne vous est rattachée. Demandez au responsable de vous y ajouter.', 'aucune ferme');
});

Deno.test('isolement : une ferme d’une autre organisation n’est jamais lue', async () => {
  const b = banc();
  const r = await demander('combien d’œufs à la ferme Conakry cette semaine ?', 'fr', b);
  egal(r, 'Je ne trouve pas la ferme « conakry » parmi les vôtres : Nord, Sud.', 'réponse');
  egal(b.appels.length, 0, 'aucune lecture');
  const en = banc();
  vrai((await demander('how many eggs at farm Conakry this week?', 'en', en)).startsWith('I can’t find the farm “conakry” among yours'), 'en');
  egal(en.appels.length, 0, 'aucune lecture');
  // La fonction ne reçoit que deux dates : ni organisation, ni ferme.
  const deux = banc();
  await demander('combien d’œufs à Sud cette semaine ?', 'fr', deux);
  egal(deux.appels, ['2026-12-14..2026-12-15'], 'seules les dates partent');
});

Deno.test('hors liste et ambiguë : la liste des questions possibles', async () => {
  const hors = await demander('combien d’œufs j’ai vendu ?');
  vrai(hors.startsWith('Je ne sais pas encore répondre à cette question.') && hors.includes('taux de ponte hier'), hors);
  const flou = await demander('combien ?');
  vrai(flou.startsWith('Je n’ai pas compris ce que vous voulez savoir.'), flou);
  vrai((await demander('how much money did I make?', 'en')).startsWith('I can’t answer this question yet.'), 'en');
});

Deno.test('sans période : aujourd’hui, et la réponse le dit', async () => {
  const b = banc({ '2026-12-15..2026-12-15': [ligne({ farmId: 'f1', farmName: 'Nord', eggs: 300, collectionDays: 1 })] });
  const r = await demander('combien d’œufs ?', 'fr', b, UNE);
  vrai(r.endsWith('Sans période précisée, je réponds pour aujourd’hui.'), r);
});

Deno.test('journal : intention, période, langue, durée ; ni texte ni chiffres', async () => {
  const b = banc();
  await demander('combien d’œufs cette semaine ?', 'fr', b);
  egal(b.logs.length, 1, 'une ligne');
  const l = b.logs[0];
  egal([l.intention, l.période, l.langue_reponse, l.succès], ['eggs', '2026-12-14..2026-12-15', 'fr', true], 'champs');
  vrai('durée_ms' in l, 'durée');
  const tout = JSON.stringify(b.logs);
  vrai(!/2700|2 700|1800|combien|œufs/.test(tout), tout);

  const panne = banc();
  panne.ports.figures = () => Promise.reject(new Error('connexion'));
  egal(await demander('combien d’œufs hier ?', 'fr', panne), 'Je n’ai pas pu lire vos chiffres. Réessayez dans un instant.', 'échec');
  egal(panne.logs[0].succès, false, 'échec journalisé');
});
