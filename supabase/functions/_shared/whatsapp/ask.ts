// Demander ses chiffres par WhatsApp (ADR-065). Sans réseau ni base.
//
// La compréhension rend un objet validé : une intention connue, une
// période valide, au plus une ferme parmi celles du membre. Rien du
// message ne devient du SQL : seules les dates partent, en paramètres, à
// `whatsapp_figures`, appelée au nom du membre. Le robot ne devine pas :
// hors liste ou ambiguë, la question reçoit la liste des questions
// possibles.

import { normalizeSpeech, numberize, parsePonte, type FarmRef } from './parse-ponte.ts';
import type { Locale } from './texts.ts';
import { numberIn } from './voice-texts.ts';

export type Intent = 'eggs' | 'broken' | 'deaths' | 'layers' | 'rate';

export type PeriodKind = 'today' | 'yesterday' | 'thisWeek' | 'lastWeek' | 'thisMonth' | 'lastMonth' | 'lastDays' | 'date';

/** `from` et `to` en `YYYY-MM-DD`, bornes comprises, jamais après aujourd'hui. */
export type Period = { kind: PeriodKind; from: string; to: string; days?: number };

export type Question = {
  intent: Intent;
  period: Period;
  /** La période d'avant, même nombre de jours ; `null` sans comparaison. */
  previous: Period | null;
  /** Une ferme citée, parmi celles du membre. */
  farmId: string | null;
  /** La période n'a pas été dite : c'est aujourd'hui, et la réponse le dit. */
  defaulted: boolean;
};

export type Understood =
  | { kind: 'question'; question: Question }
  | { kind: 'ambiguous' }
  | { kind: 'outOfScope' }
  | { kind: 'futureDate' }
  | { kind: 'invalidDate' }
  | { kind: 'unknownFarm'; name: string | null };

export type AskOptions = { today: string; farms: FarmRef[]; locale: Locale };

/** Une ligne de `whatsapp_figures` : une ferme visible par le membre. */
export type FarmFigures = {
  farmId: string;
  farmName: string;
  eggs: number;
  broken: number;
  collectionDays: number;
  layerDays: number;
  layerDeaths: number;
  layerCullings: number;
  layersAtEnd: number;
  hasLayers: boolean;
};

export const MAX_DAYS = 366;

// ---------------------------------------------------------------------
// Les mots
// ---------------------------------------------------------------------

const has = (words: string[], set: Set<string>) => words.some((w) => set.has(w));
const hasPrefix = (words: string[], stems: string[]) => words.some((w) => stems.some((s) => w.startsWith(s)));

/** Une question se reconnaît à ces mots, quelle que soit la langue. */
const ASKING = new Set([
  'combien', 'quel', 'quelle', 'quels', 'quelles', 'taux', 'effectif', 'donne', 'donnez', 'montre', 'montrez',
  'bilan', 'resume', 'how', 'what', 'whats', 'rate', 'show', 'give', 'tell', 'compare', 'compared',
  'comparaison', 'vs', 'versus',
]);

const COMPARE_PHRASES = ['par rapport', 'compare', 'comparaison', 'compared', ' vs ', ' versus ', 'than last', 'contre la', 'contre le'];

const INTENT_WORDS: { intent: Intent; words: Set<string>; stems?: string[] }[] = [
  { intent: 'rate', words: new Set(['taux', 'pourcentage', 'rate', 'percentage', 'percent']) },
  {
    intent: 'deaths',
    words: new Set(['mort', 'morte', 'morts', 'mortes', 'mortalite', 'deces', 'creve', 'crevee', 'creves', 'dead', 'died', 'death', 'deaths', 'mortality', 'culled', 'culling']),
    stems: ['reform'],
  },
  { intent: 'broken', words: new Set(['casse', 'cassee', 'casses', 'cassees', 'fele', 'felee', 'feles', 'broken', 'cracked', 'breakage']) },
  {
    intent: 'eggs',
    words: new Set(['oeuf', 'oeufs', 'ponte', 'production', 'collecte', 'collectes', 'ramasse', 'ramasses', 'egg', 'eggs', 'collected', 'laid', 'collection']),
  },
  {
    intent: 'layers',
    words: new Set(['pondeuse', 'pondeuses', 'poule', 'poules', 'effectif', 'cheptel', 'layer', 'layers', 'hen', 'hens', 'flock', 'headcount', 'birds']),
  },
];

/** Ce que la v1 ne sait pas : l'argent, les stocks, l'aliment. */
const OUT_OF_SCOPE = [
  'vente', 'vendu', 'argent', 'depense', 'stock', 'aliment', 'marge', 'benefice', 'client', 'dette', 'creance', 'prix',
  'chiffre d affaire', 'sale', 'sold', 'money', 'expense', 'feed', 'margin', 'profit', 'customer', 'debt', 'price',
  'revenue', 'cost', 'cout',
];

function wordsOf(text: string, locale: Locale): string[] {
  return normalizeSpeech(text, locale).replace(/\|/g, ' ').split(' ').filter(Boolean);
}

/**
 * Une question, et pas une saisie : un mot qui interroge, ou un point
 * d'interrogation sur un message qui n'est pas une saisie (« 240 œufs ? »
 * reste une saisie).
 */
export function isQuestion(text: string, locale: Locale, isEntry: boolean): boolean {
  const words = wordsOf(text, locale);
  const flat = ` ${words.join(' ')} `;
  if (has(words, ASKING) || COMPARE_PHRASES.some((p) => flat.includes(p))) return true;
  if (flat.includes(' how many ') || flat.includes(' how much ')) return true;
  return text.includes('?') && !isEntry;
}

// ---------------------------------------------------------------------
// Les dates
// ---------------------------------------------------------------------

function toDate(day: string): Date {
  return new Date(`${day}T00:00:00Z`);
}

function iso(d: Date): string {
  return d.toISOString().slice(0, 10);
}

export function shift(day: string, days: number): string {
  const d = toDate(day);
  d.setUTCDate(d.getUTCDate() + days);
  return iso(d);
}

function daysBetween(from: string, to: string): number {
  return Math.round((toDate(to).getTime() - toDate(from).getTime()) / 86_400_000) + 1;
}

function monthStart(day: string): string {
  return `${day.slice(0, 7)}-01`;
}

function monthEnd(day: string): string {
  const d = toDate(monthStart(day));
  d.setUTCMonth(d.getUTCMonth() + 1);
  d.setUTCDate(0);
  return iso(d);
}

/** Le lundi de la semaine. */
function monday(day: string): string {
  const dow = toDate(day).getUTCDay();
  return shift(day, -((dow + 6) % 7));
}

export function resolvePeriod(kind: Exclude<PeriodKind, 'lastDays' | 'date'>, today: string): Period {
  switch (kind) {
    case 'today':
      return { kind, from: today, to: today };
    case 'yesterday':
      return { kind, from: shift(today, -1), to: shift(today, -1) };
    case 'thisWeek':
      return { kind, from: monday(today), to: today };
    case 'lastWeek':
      return { kind, from: shift(monday(today), -7), to: shift(monday(today), -1) };
    case 'thisMonth':
      return { kind, from: monthStart(today), to: today };
    case 'lastMonth': {
      const end = shift(monthStart(today), -1);
      return { kind, from: monthStart(end), to: end };
    }
  }
}

/**
 * La période d'avant, même nombre de jours : cette semaine jusqu'à mardi
 * contre lundi et mardi de la semaine dernière ; ce mois-ci jusqu'au 15
 * contre les 15 premiers jours du mois dernier.
 */
export function previousPeriod(p: Period): Period {
  const length = daysBetween(p.from, p.to);
  switch (p.kind) {
    case 'thisWeek':
    case 'lastWeek':
      return { kind: p.kind, from: shift(p.from, -7), to: shift(p.to, -7) };
    case 'lastMonth': {
      // Un mois complet contre le mois complet d'avant.
      const from = monthStart(shift(p.from, -1));
      return { kind: p.kind, from, to: monthEnd(from) };
    }
    case 'thisMonth': {
      const from = monthStart(shift(p.from, -1));
      const to = [shift(from, length - 1), monthEnd(from)].sort()[0];
      return { kind: p.kind, from, to };
    }
    default:
      return { kind: p.kind, from: shift(p.from, -length), to: shift(p.from, -1), days: p.days };
  }
}

// ---------------------------------------------------------------------
// Comprendre
// ---------------------------------------------------------------------

type PeriodHit = { period: Period } | { refused: 'futureDate' | 'invalidDate' } | null;

function periodOf(text: string, today: string, farms: FarmRef[], locale: Locale): PeriodHit {
  const tokens = numberize(wordsOf(text, locale), locale);
  const flat = ` ${tokens.join(' ')} `;

  // « les 7 derniers jours », « last 30 days », « past 14 days », « 10 days ».
  const n = flat.match(/ (\d+) (?:derniers? )?jours? /) ?? flat.match(/ (?:derniers|last|past) (\d+) (?:jours|days?) /) ??
    flat.match(/ (\d+) (?:last |past )?days? /);
  if (n) {
    const days = Number(n[1]);
    if (!Number.isInteger(days) || days < 1 || days > MAX_DAYS) return { refused: 'invalidDate' };
    return { period: { kind: 'lastDays', from: shift(today, -(days - 1)), to: today, days } };
  }

  const named: [RegExp, Exclude<PeriodKind, 'lastDays' | 'date'> | 'beforeYesterday'][] = [
    [/ avant hier | day before yesterday /, 'beforeYesterday'],
    [/ aujourd hui | aujourdhui | ce jour | today /, 'today'],
    [/ hier | yesterday /, 'yesterday'],
    [/ (?:la )?semaine (?:derniere|passee) | last week | previous week /, 'lastWeek'],
    [/ cette semaine | semaine en cours | this week /, 'thisWeek'],
    [/ (?:le )?mois (?:dernier|passe) | last month | previous month /, 'lastMonth'],
    [/ ce mois(?: ci)? | mois en cours | this month /, 'thisMonth'],
  ];
  // Deux périodes citées (« cette semaine par rapport à la semaine
  // dernière ») : la première est celle de la question.
  let first: { at: number; kind: (typeof named)[number][1] } | null = null;
  for (const [re, kind] of named) {
    const at = flat.search(re);
    if (at >= 0 && (!first || at < first.at)) first = { at, kind };
  }
  if (first) {
    const { kind } = first;
    if (kind === 'beforeYesterday') {
      const day = shift(today, -2);
      return { period: { kind: 'date', from: day, to: day } };
    }
    return { period: resolvePeriod(kind, today) };
  }

  // « 12/12 », « 12/12/2026 » : jour, puis mois.
  const numeric = text.match(/\b(\d{1,2})\/(\d{1,2})(?:\/(\d{2}|\d{4}))?\b/);
  if (numeric) {
    const [d, m] = [Number(numeric[1]), Number(numeric[2])];
    const y = numeric[3] ? Number(numeric[3].length === 2 ? `20${numeric[3]}` : numeric[3]) : Number(today.slice(0, 4));
    const date = new Date(Date.UTC(y, m - 1, d));
    if (date.getUTCMonth() !== m - 1 || date.getUTCDate() !== d) return { refused: 'invalidDate' };
    const day = iso(date);
    return day > today ? { refused: 'futureDate' } : { period: { kind: 'date', from: day, to: day } };
  }

  // « le 12 décembre », « on the 12th », « December 5 » : l'analyseur de saisie.
  const parsed = parsePonte(text, { today, farms, locale });
  if (parsed.dateRefused) return { refused: parsed.dateRefused === 'future' ? 'futureDate' : 'invalidDate' };
  if (parsed.date) return { period: { kind: 'date', from: parsed.date, to: parsed.date } };
  return null;
}

/** Ce qui suit un nom de ferme sans en faire partie : la période, la question. */
const AFTER_NAME = new Set([
  'cette', 'ce', 'ces', 'semaine', 'mois', 'hier', 'aujourd', 'aujourdhui', 'avant', 'depuis', 'pour', 'par', 'les', 'derniers',
  'this', 'last', 'week', 'month', 'today', 'yesterday', 'since', 'for', 'compared', 'vs', 'in', 'on', 'during',
]);

function farmNameOnly(name: string): string | null {
  const kept: string[] = [];
  for (const w of name.split(' ')) {
    if (AFTER_NAME.has(w) || /^\d/.test(w)) break;
    kept.push(w);
  }
  return kept.length ? kept.join(' ') : null;
}

function intentOf(words: string[]): Intent | null {
  for (const { intent, words: set, stems } of INTENT_WORDS) {
    if (has(words, set) || (stems && hasPrefix(words, stems))) return intent;
  }
  return null;
}

export function understand(text: string, options: AskOptions): Understood {
  const { today, farms, locale } = options;
  const words = wordsOf(text, locale);
  const flat = ` ${words.join(' ')} `;

  if (OUT_OF_SCOPE.some((s) => (s.includes(' ') ? flat.includes(` ${s}`) : words.some((w) => w.startsWith(s))))) {
    return { kind: 'outOfScope' };
  }
  const intent = intentOf(words);
  if (!intent) return { kind: 'ambiguous' };

  const parsed = parsePonte(text, { today, farms, locale });
  if (parsed.farmUnknown) return { kind: 'unknownFarm', name: farmNameOnly(parsed.farmUnknown) };
  const farmId = parsed.farmId ?? null;

  const hit = periodOf(text, today, farms, locale);
  if (hit && 'refused' in hit) return { kind: hit.refused };
  const period = hit?.period ?? resolvePeriod('today', today);
  const comparing = COMPARE_PHRASES.some((p) => flat.includes(p)) && intent !== 'layers';

  return {
    kind: 'question',
    question: { intent, period, previous: comparing ? previousPeriod(period) : null, farmId, defaulted: !hit },
  };
}

// ---------------------------------------------------------------------
// Répondre
// ---------------------------------------------------------------------

const FR_DAYS = ['dim.', 'lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.'];
const FR_MONTHS = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
const EN_DAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
const EN_MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

function parts(day: string) {
  const d = toDate(day);
  return { dow: d.getUTCDay(), d: d.getUTCDate(), m: d.getUTCMonth(), y: d.getUTCFullYear() };
}

/** « lun. 14 déc. », « Mon 14 Dec » ; l'année si ce n'est pas celle d'aujourd'hui. */
export function dayText(day: string, locale: Locale, today: string, withMonth = true): string {
  const p = parts(day);
  const year = p.y !== parts(today).y ? ` ${p.y}` : '';
  if (locale === 'en') return `${EN_DAYS[p.dow]} ${p.d}${withMonth ? ` ${EN_MONTHS[p.m]}${year}` : ''}`;
  return `${FR_DAYS[p.dow]} ${p.d === 1 ? '1er' : p.d}${withMonth ? ` ${FR_MONTHS[p.m]}${year}` : ''}`;
}

/** « du lun. 14 au mar. 15 déc. », « Mon 14 to Tue 15 Dec ». */
export function rangeText(from: string, to: string, locale: Locale, today: string): string {
  if (from === to) return dayText(from, locale, today);
  const a = parts(from);
  const b = parts(to);
  const sameMonth = a.m === b.m && a.y === b.y;
  const start = sameMonth ? dayText(from, locale, today, false) : a.y === b.y ? dayText(from, locale, to) : dayText(from, locale, '0000-01-01');
  const end = dayText(to, locale, today);
  return locale === 'en' ? `${start} to ${end}` : `du ${start} au ${end}`;
}

const LABELS: Record<Locale, Record<PeriodKind, string>> = {
  fr: {
    today: 'Aujourd’hui', yesterday: 'Hier', thisWeek: 'Cette semaine', lastWeek: 'La semaine dernière',
    thisMonth: 'Ce mois-ci', lastMonth: 'Le mois dernier', lastDays: 'Les % derniers jours', date: 'Le',
  },
  en: {
    today: 'Today', yesterday: 'Yesterday', thisWeek: 'This week', lastWeek: 'Last week',
    thisMonth: 'This month', lastMonth: 'Last month', lastDays: 'The last % days', date: 'On',
  },
};

export function periodLabel(p: Period, locale: Locale, today: string): string {
  const range = rangeText(p.from, p.to, locale, today);
  if (p.kind === 'date') return `${LABELS[locale].date} ${range}`;
  return `${LABELS[locale][p.kind].replace('%', String(p.days ?? 0))} (${range})`;
}

function previousLabel(p: Period, locale: Locale, today: string): string {
  const range = rangeText(p.from, p.to, locale, today);
  return locale === 'en' ? `Previous period (${range})` : `Période précédente (${range})`;
}

const T = {
  fr: {
    eggs: (n: string) => `${n} œufs collectés`,
    trays: (t: string, u: string) => `${t} alvéoles et ${u} à l’unité`,
    broken: (n: string) => `${n} œufs cassés`,
    brokenShare: (share: string, eggs: string) => `soit ${share} des ${eggs} collectés`,
    noEggs: 'aucun œuf collecté',
    deaths: (n: number, f: (x: number) => string) => `${f(n)} ${n > 1 ? 'pondeuses mortes' : 'pondeuse morte'}`,
    cullings: (n: number, f: (x: number) => string) => `${f(n)} ${n > 1 ? 'réformées' : 'réformée'}`,
    layersAt: (when: string, n: string) => `Pondeuses présentes ${when} : ${n}.`,
    rate: (r: string) => `taux de ponte ${r}`,
    noRate: 'pas de taux de ponte, aucune collecte saisie avec des pondeuses présentes',
    gap: (d: string, pct: string | null) => `Écart : ${d}${pct ? ` (${pct})` : ''}.`,
    gapPoints: (d: string) => `Écart : ${d} point${d.replace(/[^0-9]/g, '') === '1' ? '' : 's'}.`,
    missingDay: (when: string) => `Aucune collecte saisie ${when}.`,
    missingDays: (n: number, of: number) => `Aucune collecte saisie ${n} ${n > 1 ? 'jours' : 'jour'} sur ${of}.`,
    missingFarms: (list: string) => `Jours sans collecte : ${list}.`,
    noLayers: (several: boolean) =>
      `Aucune pondeuse n’est déclarée sur ${several ? 'vos fermes' : 'cette ferme'}. Déclarez-les dans l’application, onglet Cheptel, pour obtenir l’effectif et le taux de ponte.`,
    noLayersOn: (list: string) => `Sans pondeuse déclarée : ${list}.`,
    noFarm: 'Aucune ferme ne vous est rattachée. Demandez au responsable de vous y ajouter.',
    unknownFarm: (name: string | null, list: string) =>
      `Je ne trouve pas ${name ? `la ferme « ${name} »` : 'cette ferme'} parmi les vôtres : ${list}.`,
    defaulted: 'Sans période précisée, je réponds pour aujourd’hui.',
    help:
      'Je peux vous donner : les œufs collectés, les œufs cassés, la mortalité des pondeuses, l’effectif de pondeuses, le taux de ponte, et comparer deux périodes. Par exemple : « combien d’œufs cette semaine ? », « taux de ponte hier », « œufs ce mois-ci par rapport au mois dernier ».',
    ambiguous: 'Je n’ai pas compris ce que vous voulez savoir.',
    outOfScope: 'Je ne sais pas encore répondre à cette question.',
    futureDate: 'Cette date n’est pas encore arrivée.',
    invalidDate: 'Je ne comprends pas cette période.',
    failed: 'Je n’ai pas pu lire vos chiffres. Réessayez dans un instant.',
  },
  en: {
    eggs: (n: string) => `${n} eggs collected`,
    trays: (t: string, u: string) => `${t} trays and ${u} loose`,
    broken: (n: string) => `${n} broken eggs`,
    brokenShare: (share: string, eggs: string) => `${share} of the ${eggs} collected`,
    noEggs: 'no eggs collected',
    deaths: (n: number, f: (x: number) => string) => `${f(n)} ${n === 1 ? 'layer died' : 'layers died'}`,
    cullings: (n: number, f: (x: number) => string) => `${f(n)} culled`,
    layersAt: (when: string, n: string) => `Layers present ${when}: ${n}.`,
    rate: (r: string) => `laying rate ${r}`,
    noRate: 'no laying rate, no collection recorded with layers present',
    gap: (d: string, pct: string | null) => `Difference: ${d}${pct ? ` (${pct})` : ''}.`,
    gapPoints: (d: string) => `Difference: ${d} point${d.replace(/[^0-9]/g, '') === '1' ? '' : 's'}.`,
    missingDay: (when: string) => `No collection recorded ${when}.`,
    missingDays: (n: number, of: number) => `No collection recorded on ${n} ${n > 1 ? 'days' : 'day'} out of ${of}.`,
    missingFarms: (list: string) => `Days without a collection: ${list}.`,
    noLayers: (several: boolean) =>
      `No layers are declared on ${several ? 'your farms' : 'this farm'}. Declare them in the app, Flock tab, to get the headcount and the laying rate.`,
    noLayersOn: (list: string) => `No layers declared: ${list}.`,
    noFarm: 'No farm is assigned to you. Ask your supervisor to add you.',
    unknownFarm: (name: string | null, list: string) =>
      `I can’t find ${name ? `the farm “${name}”` : 'this farm'} among yours: ${list}.`,
    defaulted: 'No period given, so I answer for today.',
    help:
      'I can give you: eggs collected, broken eggs, layer deaths, the number of layers, the laying rate, and compare two periods. For example: “how many eggs this week?”, “laying rate yesterday”, “eggs this month compared to last month”.',
    ambiguous: 'I didn’t understand what you want to know.',
    outOfScope: 'I can’t answer this question yet.',
    futureDate: 'This date hasn’t come yet.',
    invalidDate: 'I don’t understand this period.',
    failed: 'I couldn’t read your figures. Try again in a moment.',
  },
};

type Totals = { eggs: number; broken: number; deaths: number; cullings: number; layerDays: number; rateEggs: number };

function totals(rows: FarmFigures[]): Totals {
  const t: Totals = { eggs: 0, broken: 0, deaths: 0, cullings: 0, layerDays: 0, rateEggs: 0 };
  for (const r of rows) {
    t.eggs += r.eggs;
    t.broken += r.broken;
    t.deaths += r.layerDeaths;
    t.cullings += r.layerCullings;
    // Le taux ne compte que les fermes qui ont des pondeuses-jours.
    if (r.layerDays > 0) {
      t.layerDays += r.layerDays;
      t.rateEggs += r.eggs;
    }
  }
  return t;
}

/** Le taux de l'application : œufs ÷ pondeuses-jours des jours de collecte. */
function rateOf(t: Pick<Totals, 'layerDays' | 'rateEggs'>): number | null {
  return t.layerDays > 0 ? (t.rateEggs * 100) / t.layerDays : null;
}

function percent(value: number, locale: Locale): string {
  const s = new Intl.NumberFormat(locale === 'en' ? 'en' : 'fr-FR', { maximumFractionDigits: 1, minimumFractionDigits: 1 }).format(value);
  return locale === 'en' ? `${s}%` : `${s} %`;
}

function signed(value: number, f: (x: number) => string): string {
  return value > 0 ? `+${f(value)}` : value < 0 ? `-${f(-value)}` : f(0);
}

/** La valeur d'une intention, en une phrase sans période. */
function valueText(intent: Intent, rows: FarmFigures[], locale: Locale): string {
  const t = T[locale];
  const n = numberIn(locale);
  const s = totals(rows);
  switch (intent) {
    case 'eggs':
      return s.eggs === 0 ? t.noEggs : `${t.eggs(n(s.eggs))} (${t.trays(n(Math.floor(s.eggs / 30)), n(s.eggs % 30))})`;
    case 'broken':
      return s.eggs === 0
        ? `${t.broken(n(s.broken))}, ${t.noEggs}`
        : `${t.broken(n(s.broken))}, ${t.brokenShare(percent((s.broken * 100) / s.eggs, locale), n(s.eggs))}`;
    case 'deaths':
      return s.cullings > 0 ? `${t.deaths(s.deaths, n)}, ${t.cullings(s.cullings, n)}` : t.deaths(s.deaths, n);
    case 'rate': {
      const r = rateOf(s);
      return r === null ? t.noRate : t.rate(percent(r, locale));
    }
    case 'layers':
      return n(rows.reduce((a, r) => a + r.layersAtEnd, 0));
  }
}

/** La ligne d'une ferme, quand il y en a plusieurs. */
function farmLine(intent: Intent, r: FarmFigures, locale: Locale): string {
  const n = numberIn(locale);
  const sep = locale === 'en' ? ':' : ' :';
  switch (intent) {
    case 'eggs':
      return `• ${r.farmName}${sep} ${n(r.eggs)}`;
    case 'broken':
      return `• ${r.farmName}${sep} ${n(r.broken)}`;
    case 'deaths':
      return `• ${r.farmName}${sep} ${n(r.layerDeaths)}${r.layerCullings ? ` + ${n(r.layerCullings)}` : ''}`;
    case 'layers':
      return `• ${r.farmName}${sep} ${n(r.layersAtEnd)}`;
    case 'rate': {
      const rate = rateOf({ layerDays: r.layerDays, rateEggs: r.eggs });
      return `• ${r.farmName}${sep} ${rate === null ? (locale === 'en' ? 'not computed' : 'non calculé') : percent(rate, locale)}`;
    }
  }
}

function missingNote(rows: FarmFigures[], p: Period, locale: Locale, today: string): string | null {
  const t = T[locale];
  const length = daysBetween(p.from, p.to);
  const gaps = rows.map((r) => ({ name: r.farmName, missing: length - r.collectionDays })).filter((g) => g.missing > 0);
  if (!gaps.length) return null;
  if (rows.length > 1) {
    return t.missingFarms(gaps.map((g) => `${g.name} ${numberIn(locale)(g.missing)}`).join(', '));
  }
  if (length === 1) {
    const when = p.kind === 'today'
      ? (locale === 'en' ? 'today' : 'aujourd’hui')
      : p.kind === 'yesterday'
      ? (locale === 'en' ? 'yesterday' : 'hier')
      : `${locale === 'en' ? 'on' : 'le'} ${dayText(p.from, locale, today)}`;
    return t.missingDay(when);
  }
  return t.missingDays(gaps[0].missing, length);
}

export type Ports = {
  /** `whatsapp_figures(from, to)`, au nom du membre : seules ses fermes. */
  figures: (from: string, to: string) => Promise<FarmFigures[]>;
  now: () => number;
  /** Jamais le texte ni les chiffres. */
  log: (details: Record<string, unknown>) => void;
};

function helpFor(kind: 'ambiguous' | 'outOfScope', locale: Locale): string {
  return `${T[locale][kind]}\n\n${T[locale].help}`;
}

/** La réponse à une question : une phrase courte, dans la langue de l'échange. */
export async function answerQuestion(text: string, options: AskOptions, ports: Ports): Promise<string> {
  const started = ports.now();
  const { locale, today } = options;
  const t = T[locale];
  const understood = understand(text, options);
  const base = { langue_reponse: locale };

  if (understood.kind !== 'question') {
    ports.log({ ...base, intention: understood.kind, succès: true, durée_ms: ports.now() - started });
    switch (understood.kind) {
      case 'ambiguous':
      case 'outOfScope':
        return helpFor(understood.kind, locale);
      case 'futureDate':
        return t.futureDate;
      case 'invalidDate':
        return `${t.invalidDate}\n\n${t.help}`;
      case 'unknownFarm':
        return t.unknownFarm(understood.name, options.farms.map((f) => f.name).join(', ') || '-');
    }
  }

  const q = understood.question;
  const logged = {
    ...base,
    intention: q.intent,
    comparaison: Boolean(q.previous),
    période: `${q.period.from}..${q.period.to}`,
    ...(q.previous ? { période_précédente: `${q.previous.from}..${q.previous.to}` } : {}),
    ferme: q.farmId ? 'citée' : 'toutes',
  };
  try {
    const pick = (rows: FarmFigures[]) => (q.farmId ? rows.filter((r) => r.farmId === q.farmId) : rows);
    const rows = pick(await ports.figures(q.period.from, q.period.to));
    if (q.farmId && !rows.length) {
      ports.log({ ...logged, succès: true, issue: 'ferme introuvable', durée_ms: ports.now() - started });
      return t.unknownFarm(null, options.farms.map((f) => f.name).join(', ') || '-');
    }
    if (!rows.length) {
      ports.log({ ...logged, succès: true, issue: 'aucune ferme', durée_ms: ports.now() - started });
      return t.noFarm;
    }
    const before = q.previous ? pick(await ports.figures(q.previous.from, q.previous.to)) : null;
    const body = compose(q, rows, before, options);
    ports.log({ ...logged, succès: true, durée_ms: ports.now() - started });
    return body;
  } catch (error) {
    ports.log({ ...logged, succès: false, erreur: error instanceof Error ? error.name : 'inconnue', durée_ms: ports.now() - started });
    return t.failed;
  }
}

function compose(q: Question, rows: FarmFigures[], before: FarmFigures[] | null, options: AskOptions): string {
  const { locale, today } = options;
  const t = T[locale];
  const n = numberIn(locale);
  const lines: string[] = [];
  const several = rows.length > 1;
  const needsLayers = q.intent === 'layers' || q.intent === 'rate';

  if (needsLayers && rows.every((r) => !r.hasLayers)) return t.noLayers(several);

  if (q.intent === 'layers') {
    const when = q.defaulted || q.period.to === today
      ? (locale === 'en' ? `today (${dayText(today, locale, today)})` : `aujourd’hui (${dayText(today, locale, today)})`)
      : `${locale === 'en' ? 'on' : 'le'} ${dayText(q.period.to, locale, today)}`;
    lines.push(t.layersAt(when, valueText('layers', rows, locale)));
  } else {
    lines.push(`${periodLabel(q.period, locale, today)}${locale === 'en' ? ':' : ' :'} ${valueText(q.intent, rows, locale)}.`);
  }
  if (several) lines.push(...rows.map((r) => farmLine(q.intent, r, locale)));

  if (before) {
    lines.push(`${previousLabel(q.previous!, locale, today)}${locale === 'en' ? ':' : ' :'} ${valueText(q.intent, before, locale)}.`);
    if (q.intent === 'rate') {
      const a = rateOf(totals(rows));
      const b = rateOf(totals(before));
      if (a !== null && b !== null) {
        const d = new Intl.NumberFormat(locale === 'en' ? 'en' : 'fr-FR', { maximumFractionDigits: 1, minimumFractionDigits: 1 }).format(Math.abs(a - b));
        lines.push(t.gapPoints(`${a - b > 0 ? '+' : a - b < 0 ? '-' : ''}${d}`));
      }
    } else {
      const key = q.intent === 'eggs' ? 'eggs' : q.intent === 'broken' ? 'broken' : 'deaths';
      const a = totals(rows)[key];
      const b = totals(before)[key];
      lines.push(t.gap(signed(a - b, n), b > 0 ? `${a - b >= 0 ? '+' : '-'}${percent(Math.abs(a - b) * 100 / b, locale)}` : null));
    }
  }

  if (q.intent !== 'layers' && q.intent !== 'deaths') {
    const missing = missingNote(rows, q.period, locale, today);
    if (missing) lines.push(missing);
  }
  if (needsLayers && several) {
    const without = rows.filter((r) => !r.hasLayers).map((r) => r.farmName);
    if (without.length) lines.push(t.noLayersOn(without.join(', ')));
  }
  if (q.defaulted && q.intent !== 'layers') lines.push(t.defaulted);
  return lines.join('\n');
}
