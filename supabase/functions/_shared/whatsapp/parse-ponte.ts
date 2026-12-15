// Ce que veut dire une saisie libre (ADR-056) : un vocal transcrit, ou un
// texte tapé sans passer par le menu. Sans réseau ni base.
//
// Un seul analyseur pour la voix et le texte : à règles, prévisible, et
// toujours suivi d'une confirmation. Il ne devine pas : un nombre qui ne
// touche aucun mot-clé est ignoré.

import type { Category } from './conversation.ts';
import type { Locale } from './texts.ts';
import { voiceTexts, type VoiceTexts } from './voice-texts.ts';

export const EGGS_PER_TRAY = 30;
const MAX = 100_000;
const TRANSCRIPT_MAX = 120;

export type FarmRef = { id: string; name: string };
export type Field = 'eggs' | 'broken' | 'trays' | 'deaths' | 'feed' | 'farm' | 'date';
export type FeedUnit = 'sac' | 'kg';
export type Source = 'voice' | 'text';

export type Parsed = {
  eggs?: number;
  broken?: number;
  trays?: number;
  deaths?: number;
  deathCategory?: Category;
  feed?: { quantity: number; unit: FeedUnit | null };
  farmId?: string;
  farmName?: string;
  /** Ferme citée que rien ne désigne. */
  farmUnknown?: string;
  /** `YYYY-MM-DD`, seulement si une date est citée et valable. */
  date?: string;
  dateLabel?: 'aujourd’hui' | 'hier' | 'avant-hier';
  dateRefused?: 'future' | 'invalid';
  fields: Field[];
};

/** `locale` : la langue de l'échange, français par défaut. */
export type ParseOptions = { today: string; farms: FarmRef[]; locale?: Locale };

// ---------------------------------------------------------------------
// Mots
// ---------------------------------------------------------------------

/**
 * Minuscules, sans accents, « œ » en « oe » ; `|` marque une fin de
 * proposition. En français, « 1.200 » est un millier et « 2,5 » un décimal ;
 * en anglais, « 1,200 » est un millier et « 2.5 » un décimal, et « 12th »
 * perd son suffixe.
 */
export function normalizeSpeech(text: string, locale: Locale = 'fr'): string {
  let s = text
    .replace(/[œŒ]/g, 'oe')
    .replace(/[æÆ]/g, 'ae')
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase();
  if (locale === 'en') {
    s = s
      .replace(/(\d),(\d{3})(?!\d)/g, '$1$2')
      .replace(/(\d)\.(\d)/g, '$1§$2')
      .replace(/\b(\d+)(st|nd|rd|th)\b/g, '$1');
  } else {
    s = s.replace(/(\d)\.(\d{3})(?!\d)/g, '$1$2').replace(/(\d),(\d)/g, '$1§$2');
  }
  return s
    .replace(/[,;.!?\n\r]+/g, ' | ')
    .replace(/§/g, '.')
    .replace(/[^a-z0-9.| ]+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

export type Token = string | number;

type Keyword = { field: 'eggs' | 'broken' | 'trays' | 'deaths' | 'feed'; unit?: FeedUnit };

/** Les mots d'une langue : nombres, mots-clés, liaisons, dates. */
type Lexicon = {
  units: Record<string, number>;
  tens: Record<string, number>;
  hundred: Set<string>;
  thousand: Set<string>;
  dozen: Set<string>;
  zero: Set<string>;
  /** « quatre-vingts » : 4 × 20. */
  vigesimal: boolean;
  /** Le mot qui lie deux parties d'un nombre : « et », « and ». */
  joinWord: string;
  /** « soixante et onze », « two hundred and forty ». */
  join: (words: string[], i: number, cur: number) => boolean;
  /** « a hundred », « a dozen » : un article qui vaut 1. */
  one: Set<string>;
  /** Ce qui précède un jour du mois : « le 12 », « on the 12th ». */
  dateLead: Set<string>;
  keywords: Record<string, Keyword>;
  category: Record<string, Category>;
  farmWords: Set<string>;
  links: Set<string>;
  fillers: Set<string>;
  boundaries: Set<string>;
  months: string[];
  /** Les jours nommés : retire les mots, rend la date. */
  namedDay: (tokens: Token[], i: number, today: string) => { take: number; hit: DateHit } | null;
};

const FR_KEYWORDS: Record<string, Keyword> = {
  oeuf: { field: 'eggs' },
  ponte: { field: 'eggs' },
  casse: { field: 'broken' },
  cassee: { field: 'broken' },
  fele: { field: 'broken' },
  felee: { field: 'broken' },
  fendu: { field: 'broken' },
  fendue: { field: 'broken' },
  alveole: { field: 'trays' },
  plateau: { field: 'trays' },
  plaque: { field: 'trays' },
  plaquette: { field: 'trays' },
  mort: { field: 'deaths' },
  morte: { field: 'deaths' },
  mortalite: { field: 'deaths' },
  deces: { field: 'deaths' },
  creve: { field: 'deaths' },
  crevee: { field: 'deaths' },
  aliment: { field: 'feed' },
  sac: { field: 'feed', unit: 'sac' },
  kg: { field: 'feed', unit: 'kg' },
  kilo: { field: 'feed', unit: 'kg' },
  kilogramme: { field: 'feed', unit: 'kg' },
};

const FR_CATEGORY: Record<string, Category> = {
  poussin: 'chick', poussins: 'chick',
  pondeuse: 'layer', pondeuses: 'layer', poule: 'layer', poules: 'layer',
};

const FR_FARM_WORDS = new Set(['ferme', 'fermes', 'batiment', 'batiments', 'poulailler']);
const FR_LINKS = new Set(['de', 'du', 'la', 'l', 'd', 'des', 'le']);

const FR: Lexicon = {
  units: {
    un: 1, une: 1, deux: 2, trois: 3, quatre: 4, cinq: 5, six: 6, sept: 7, huit: 8, neuf: 9,
    dix: 10, onze: 11, douze: 12, treize: 13, quatorze: 14, quinze: 15, seize: 16,
  },
  tens: {
    vingt: 20, vingts: 20, trente: 30, quarante: 40, cinquante: 50, soixante: 60,
    septante: 70, huitante: 80, octante: 80, nonante: 90,
  },
  hundred: new Set(['cent', 'cents']),
  thousand: new Set(['mille']),
  dozen: new Set(['douzaine', 'douzaines']),
  zero: new Set(['zero']),
  vigesimal: true,
  joinWord: 'et',
  join: (words, i) => ['un', 'une', 'onze'].includes(words[i + 1]),
  one: new Set(),
  dateLead: new Set(['le', 'du']),
  keywords: FR_KEYWORDS,
  category: FR_CATEGORY,
  farmWords: FR_FARM_WORDS,
  links: FR_LINKS,
  fillers: new Set([
    ...FR_LINKS, ...FR_FARM_WORDS, ...Object.keys(FR_CATEGORY),
    'les', 'en', 'au', 'aux', 'a', 'ai', 'avons', 'avez', 'ont', 'on', 'nous', 'j', 'il', 'y', 'eu', 'ca',
    'est', 'sont', 'etait', 'fait', 'font', 'dont', 'environ', 'seulement', 'total',
    'plein', 'pleins', 'pleine', 'pleines', 'bon', 'bons', 'bonne', 'bonnes', 'entier', 'entiers',
    'pondu', 'pondus', 'ramasse', 'ramasses', 'ramassee', 'ramassees', 'collecte', 'collectes',
    'recolte', 'recoltes', 'poulet', 'poulets',
    'bonjour', 'bonsoir', 'salut', 'euh', 'heu', 'hum', 'ben', 'bah', 'alors', 'donc', 'voila', 'ce', 'matin', 'soir',
  ]),
  boundaries: new Set(['|', 'et', 'puis', 'plus']),
  months: [
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin',
    'juillet', 'aout', 'septembre', 'octobre', 'novembre', 'decembre',
  ],
  namedDay: (tokens, i, today) => {
    const w = tokens[i];
    const next = tokens[i + 1];
    if (w === 'aujourd' && next === 'hui') return { take: 2, hit: { date: today, dateLabel: 'aujourd’hui' } };
    if (w === 'aujourdhui') return { take: 1, hit: { date: today, dateLabel: 'aujourd’hui' } };
    if (w === 'avant' && next === 'hier') return { take: 2, hit: { date: shift(today, -2), dateLabel: 'avant-hier' } };
    if (w === 'hier') return { take: 1, hit: { date: shift(today, -1), dateLabel: 'hier' } };
    if (w === 'demain') return { take: 1, hit: { dateRefused: 'future' } };
    if (w === 'apres' && next === 'demain') return { take: 2, hit: { dateRefused: 'future' } };
    return null;
  },
};

const EN_KEYWORDS: Record<string, Keyword> = {
  egg: { field: 'eggs' },
  broken: { field: 'broken' },
  broke: { field: 'broken' },
  cracked: { field: 'broken' },
  crack: { field: 'broken' },
  tray: { field: 'trays' },
  crate: { field: 'trays' },
  flat: { field: 'trays' },
  dead: { field: 'deaths' },
  died: { field: 'deaths' },
  death: { field: 'deaths' },
  mortality: { field: 'deaths' },
  mortalitie: { field: 'deaths' },
  feed: { field: 'feed' },
  bag: { field: 'feed', unit: 'sac' },
  sack: { field: 'feed', unit: 'sac' },
  kg: { field: 'feed', unit: 'kg' },
  kilo: { field: 'feed', unit: 'kg' },
  kilogram: { field: 'feed', unit: 'kg' },
};

const EN_CATEGORY: Record<string, Category> = {
  chick: 'chick', chicks: 'chick',
  layer: 'layer', layers: 'layer', hen: 'layer', hens: 'layer',
};

const EN_FARM_WORDS = new Set(['farm', 'farms', 'house', 'barn', 'coop', 'building']);
const EN_LINKS = new Set(['of', 'the', 'at', 'in']);
const EN_NUMBER_WORDS = new Set([
  'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve',
  'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen',
  'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety',
]);

const EN: Lexicon = {
  units: {
    one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9, ten: 10,
    eleven: 11, twelve: 12, thirteen: 13, fourteen: 14, fifteen: 15, sixteen: 16, seventeen: 17,
    eighteen: 18, nineteen: 19,
  },
  tens: { twenty: 20, thirty: 30, forty: 40, fifty: 50, sixty: 60, seventy: 70, eighty: 80, ninety: 90 },
  hundred: new Set(['hundred', 'hundreds']),
  thousand: new Set(['thousand', 'thousands']),
  dozen: new Set(['dozen', 'dozens']),
  zero: new Set(['zero', 'nought', 'none']),
  vigesimal: false,
  joinWord: 'and',
  // « two hundred and forty » : « and » ne coupe qu'entre deux nombres.
  join: (words, i, cur) => cur % 100 === 0 && cur > 0 && EN_NUMBER_WORDS.has(words[i + 1]),
  one: new Set(['a', 'an']),
  dateLead: new Set(['on', 'the']),
  keywords: EN_KEYWORDS,
  category: EN_CATEGORY,
  farmWords: EN_FARM_WORDS,
  links: EN_LINKS,
  fillers: new Set([
    ...EN_LINKS, ...EN_FARM_WORDS, ...Object.keys(EN_CATEGORY),
    'a', 'an', 'we', 'i', 'have', 'had', 'has', 'got', 'get', 'there', 'were', 'was', 'are', 'is', 'it',
    'about', 'around', 'only', 'total', 'good', 'full', 'whole', 'this', 'morning', 'evening', 'afternoon',
    'collected', 'collect', 'picked', 'laid', 'gathered', 'birds', 'bird', 'chickens', 'chicken',
    'hello', 'hi', 'hey', 'um', 'uh', 'so', 'well', 'today', 'my', 'our', 'from', 'for', 'with', 'out',
  ]),
  boundaries: new Set(['|', 'and', 'then', 'plus', 'also']),
  months: [
    'january', 'february', 'march', 'april', 'may', 'june',
    'july', 'august', 'september', 'october', 'november', 'december',
  ],
  namedDay: (tokens, i, today) => {
    const w = tokens[i];
    const at = (k: number) => tokens[i + k];
    if (w === 'today') return { take: 1, hit: { date: today, dateLabel: 'aujourd’hui' } };
    if (w === 'day' && at(1) === 'before' && at(2) === 'yesterday') {
      return { take: 3, hit: { date: shift(today, -2), dateLabel: 'avant-hier' } };
    }
    if (w === 'the' && at(1) === 'day' && at(2) === 'before' && at(3) === 'yesterday') {
      return { take: 4, hit: { date: shift(today, -2), dateLabel: 'avant-hier' } };
    }
    if (w === 'yesterday') return { take: 1, hit: { date: shift(today, -1), dateLabel: 'hier' } };
    if (w === 'tomorrow') return { take: 1, hit: { dateRefused: 'future' } };
    if (w === 'day' && at(1) === 'after' && at(2) === 'tomorrow') return { take: 3, hit: { dateRefused: 'future' } };
    return null;
  },
};

function lexicon(locale: Locale): Lexicon {
  return locale === 'en' ? EN : FR;
}

/**
 * Les nombres en lettres deviennent des nombres : « deux cent quarante »,
 * « quatre vingt dix neuf », « soixante et onze », « mille deux cents »,
 * « une douzaine » ; « two hundred and forty », « a dozen ». Les chiffres
 * aussi, « 1 200 » compris.
 */
export function numberize(words: string[], locale: Locale = 'fr'): Token[] {
  const lx = lexicon(locale);
  const out: Token[] = [];
  let active = false;
  let total = 0;
  let cur = 0;
  const flush = () => {
    if (active) out.push(total + cur);
    active = false;
    total = 0;
    cur = 0;
  };

  for (let i = 0; i < words.length; i++) {
    const w = words[i];
    if (/^\d+(\.\d+)?$/.test(w)) {
      flush();
      let n = Number(w);
      // « 1 200 » : un groupe de trois chiffres prolonge le précédent, sauf
      // après « le » ou un mois, où « le 12 240 œufs » et « December 5 240
      // eggs » sont une date suivie d'un nombre.
      const afterDate = lx.dateLead.has(words[i - 1]) || lx.months.includes(words[i - 1]);
      while (/^\d{1,3}$/.test(w) && /^\d{3}$/.test(words[i + 1] ?? '') && !afterDate) {
        n = n * 1000 + Number(words[++i]);
      }
      out.push(n);
      continue;
    }
    if (lx.zero.has(w)) {
      flush();
      out.push(0);
      continue;
    }
    if (lx.one.has(w) && (lx.hundred.has(words[i + 1]) || lx.thousand.has(words[i + 1]) || lx.dozen.has(words[i + 1]))) {
      flush();
      active = true;
      cur = 1;
      continue;
    }
    if (w in lx.units) {
      const v = lx.units[w];
      if (!(active && cur % 10 === 0 && (cur % 100) + v < 100)) flush();
      active = true;
      cur += v;
      continue;
    }
    if (w in lx.tens) {
      const v = lx.tens[w];
      if (lx.vigesimal && active && v === 20 && cur % 100 === 4) {
        cur += 76;
        continue;
      }
      if (!(active && cur % 100 === 0)) flush();
      active = true;
      cur += v;
      continue;
    }
    if (lx.hundred.has(w)) {
      if (active && cur >= 100) flush();
      cur = (cur === 0 ? 1 : cur) * 100;
      active = true;
      continue;
    }
    if (lx.thousand.has(w)) {
      total = (total + cur || 1) * 1000;
      cur = 0;
      active = true;
      continue;
    }
    if (lx.dozen.has(w)) {
      cur = (cur === 0 ? 1 : cur) * 12;
      active = true;
      flush();
      continue;
    }
    if (active && w === lx.joinWord && lx.join(words, i, total + cur)) continue;
    flush();
    out.push(w);
  }
  flush();
  return out;
}

function keyword(token: Token, lx: Lexicon): Keyword | null {
  if (typeof token !== 'string') return null;
  return lx.keywords[token] ?? (token.length > 3 ? lx.keywords[token.replace(/[sx]$/, '')] : undefined) ?? null;
}

// ---------------------------------------------------------------------
// Dates (ADR-015 : jamais dans le futur)
// ---------------------------------------------------------------------

function iso(d: Date): string {
  return d.toISOString().slice(0, 10);
}

function shift(day: string, days: number): string {
  const d = new Date(`${day}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return iso(d);
}

function dayOf(year: number, month: number, day: number): string | null {
  const d = new Date(Date.UTC(year, month - 1, day));
  return d.getUTCMonth() === month - 1 && d.getUTCDate() === day ? iso(d) : null;
}

type DateHit = Pick<Parsed, 'date' | 'dateLabel' | 'dateRefused'>;

const isDay = (t: Token | undefined): t is number => typeof t === 'number' && Number.isInteger(t) && t >= 1 && t <= 31;
const isYear = (t: Token | undefined): t is number => typeof t === 'number' && t >= 2000 && t <= 2100;

/** Un jour et un mois cités : jamais dans le futur, jamais inexistant. */
function fullDate(day: number, month: number, year: number | null, today: string): DateHit {
  const [y] = today.split('-').map(Number);
  const date = dayOf(year ?? y, month, day);
  return !date ? { dateRefused: 'invalid' } : date > today ? { dateRefused: 'future' } : { date };
}

/** « le 12 » : ce mois-ci, ou le mois dernier si le 12 n'est pas encore arrivé. */
function dayOnly(day: number, today: string): DateHit {
  const [y, m, d] = today.split('-').map(Number);
  const date = day <= d ? dayOf(y, m, day) : dayOf(m === 1 ? y - 1 : y, m === 1 ? 12 : m - 1, day);
  return date ? { date } : { dateRefused: 'invalid' };
}

/** Retire les dates des jetons ; rend la dernière citée. */
function takeDate(tokens: Token[], today: string, lx: Lexicon): DateHit | null {
  let hit: DateHit | null = null;
  const monthOf = (t: Token | undefined) => (typeof t === 'string' ? lx.months.indexOf(t) : -1);
  for (let i = 0; i < tokens.length; i++) {
    const drop = (n: number) => tokens.splice(i, n, '|');
    const named = lx.namedDay(tokens, i, today);
    if (named) {
      drop(named.take);
      hit = named.hit;
      continue;
    }
    // « le 12 », « le 12 décembre 2026 », « on the 12th of December ».
    if (lx.dateLead.has(String(tokens[i]))) {
      let k = i + 1;
      while (lx.dateLead.has(String(tokens[k]))) k++;
      const day = tokens[k];
      if (isDay(day) && !keyword(tokens[k + 1] ?? '', lx)) {
        let m = k + 1;
        if (tokens[m] === 'of' && monthOf(tokens[m + 1]) >= 0) m++;
        const month = monthOf(tokens[m]);
        if (month >= 0) {
          const year = isYear(tokens[m + 1]) ? (tokens[m + 1] as number) : null;
          drop(m - i + (year ? 2 : 1));
          hit = fullDate(day, month + 1, year, today);
        } else {
          drop(k - i + 1);
          hit = dayOnly(day, today);
        }
        continue;
      }
    }
    if (lx !== EN) continue;
    // « December 12 », « 12 December 2026 » : l'anglais se passe de « le ».
    const month = monthOf(tokens[i]);
    if (month >= 0 && isDay(tokens[i + 1]) && !keyword(tokens[i + 2] ?? '', lx)) {
      const year = isYear(tokens[i + 2]) ? (tokens[i + 2] as number) : null;
      const day = tokens[i + 1] as number;
      drop(year ? 3 : 2);
      hit = fullDate(day, month + 1, year, today);
    } else if (isDay(tokens[i]) && monthOf(tokens[i + 1]) >= 0) {
      const year = isYear(tokens[i + 2]) ? (tokens[i + 2] as number) : null;
      const day = tokens[i] as number;
      const m = monthOf(tokens[i + 1]);
      drop(year ? 3 : 2);
      hit = fullDate(day, m + 1, year, today);
    }
  }
  return hit;
}

// ---------------------------------------------------------------------
// Ferme
// ---------------------------------------------------------------------

function wordsOf(text: string, locale: Locale): Token[] {
  return numberize(normalizeSpeech(text, locale).split(' ').filter(Boolean), locale);
}

/** Ce qui se retire d'un nom de ferme, quelle que soit la langue : « Ferme Kindia » se dit « Kindia farm ». */
const NAME_NOISE = new Set([...FR.farmWords, ...FR.links, ...EN.farmWords, ...EN.links]);

type FarmHit = { farm?: FarmRef; unknown?: string };

function takeFarm(tokens: Token[], farms: FarmRef[], locale: Locale): FarmHit | null {
  const lx = lexicon(locale);
  const LINKS = lx.links;
  const FARM_WORDS = lx.farmWords;
  const afterFarmWord = (at: number): boolean => {
    let k = at - 1;
    while (k >= 0 && LINKS.has(String(tokens[k]))) k--;
    return k >= 0 && FARM_WORDS.has(String(tokens[k]));
  };

  let best: { farm: FarmRef; start: number; length: number } | null = null;
  let tie = false;
  for (const farm of farms) {
    const full = wordsOf(farm.name, locale).map(String);
    const core = full.filter((w) => !NAME_NOISE.has(w));
    const name = core.length ? core : full;
    if (!name.length) continue;
    // Un nom court ou un numéro (« Ferme A », « Bâtiment 2 ») ne compte
    // qu'après « ferme » ou « bâtiment ».
    const strong = name.join('').length >= 3 && !/^\d+$/.test(name.join(''));
    for (let i = 0; i + name.length <= tokens.length; i++) {
      if (!name.every((w, k) => String(tokens[i + k]) === w)) continue;
      if (!strong && !afterFarmWord(i)) continue;
      if (!best || name.length > best.length) {
        best = { farm, start: i, length: name.length };
        tie = false;
      } else if (name.length === best.length && best.farm.id !== farm.id) {
        tie = true;
      }
    }
  }
  if (best && !tie) {
    let start = best.start;
    while (start > 0 && (LINKS.has(String(tokens[start - 1])) || FARM_WORDS.has(String(tokens[start - 1])))) start--;
    tokens.splice(start, best.start + best.length - start, '|');
    return { farm: best.farm };
  }

  // « ferme Mamou » sans ferme de ce nom : on le dira.
  for (let i = 0; i < tokens.length; i++) {
    if (!FARM_WORDS.has(String(tokens[i]))) continue;
    let k = i + 1;
    while (LINKS.has(String(tokens[k]))) k++;
    const name: string[] = [];
    while (
      name.length < 3 && k < tokens.length && typeof tokens[k] === 'string' &&
      !lx.boundaries.has(tokens[k] as string) && !lx.fillers.has(tokens[k] as string) && !keyword(tokens[k], lx)
    ) {
      name.push(tokens[k++] as string);
    }
    if (name.length) {
      tokens.splice(i, k - i, '|');
      return { unknown: name.join(' ') };
    }
  }
  return null;
}

// ---------------------------------------------------------------------
// Nombres et mots-clés
// ---------------------------------------------------------------------

type Item = { num: number } | { kw: Keyword } | { other: true };

/**
 * Dans une proposition, un nombre se rattache au mot-clé qui le suit
 * (« 240 œufs ») ou qui le précède (« cassés 5 ») : on garde le sens de
 * lecture qui rattache le plus de nombres, celui qui suit à égalité.
 */
function pairsOf(items: Item[]): { kw: Keyword; value: number }[] {
  const read = (forward: boolean) => {
    const found: { kw: Keyword; value: number }[] = [];
    for (let j = 0; j + 1 < items.length; j++) {
      const [a, b] = forward ? [items[j], items[j + 1]] : [items[j + 1], items[j]];
      if ('num' in a && 'kw' in b) {
        found.push({ kw: b.kw, value: a.num });
        j++;
      }
    }
    return found;
  };
  const forward = read(true);
  const backward = read(false);
  return backward.length > forward.length ? backward : forward;
}

export function parsePonte(text: string, options: ParseOptions): Parsed {
  const locale = options.locale ?? 'fr';
  const lx = lexicon(locale);
  const tokens = wordsOf(text, locale);
  const date = takeDate(tokens, options.today, lx);
  const farm = takeFarm(tokens, options.farms, locale);

  const result: Parsed = { fields: [] };
  const fields = new Set<Field>();

  let segment: Token[] = [];
  const close = () => {
    const items: Item[] = [];
    let category: Category | undefined;
    for (const w of segment) {
      if (typeof w === 'string' && lx.category[w]) category ??= lx.category[w];
      if (typeof w === 'number') items.push({ num: w });
      else if (keyword(w, lx)) items.push({ kw: keyword(w, lx)! });
      else if (!lx.fillers.has(w)) items.push({ other: true });
    }
    // « œufs cassés », « broken eggs » : un seul mot-clé, les cassés.
    for (let j = 0; j + 1 < items.length; j++) {
      const a = items[j];
      const b = items[j + 1];
      if (!('kw' in a && 'kw' in b)) continue;
      if (a.kw.field === 'eggs' && b.kw.field === 'broken') items.splice(j, 1);
      else if (locale === 'en' && a.kw.field === 'broken' && b.kw.field === 'eggs') items.splice(j + 1, 1);
    }
    for (const { kw, value } of pairsOf(items)) {
      if (value < 0 || value > MAX) continue;
      if (kw.field === 'feed') {
        // Une correction dite après l'emporte : la dernière valeur reste.
        result.feed = { quantity: value, unit: kw.unit ?? result.feed?.unit ?? null };
        fields.add('feed');
        continue;
      }
      if (!Number.isInteger(value)) continue;
      result[kw.field] = value;
      fields.add(kw.field);
      if (kw.field === 'deaths') result.deathCategory = category ?? 'layer';
    }
    segment = [];
  };
  for (const w of tokens) {
    if (typeof w === 'string' && lx.boundaries.has(w)) close();
    else segment.push(w);
  }
  close();

  if (date) {
    Object.assign(result, date);
    fields.add('date');
  }
  if (farm?.farm) {
    result.farmId = farm.farm.id;
    result.farmName = farm.farm.name;
    fields.add('farm');
  } else if (farm?.unknown) {
    result.farmUnknown = farm.unknown;
  }
  result.fields = (['eggs', 'broken', 'trays', 'deaths', 'feed', 'farm', 'date'] as Field[]).filter((f) => fields.has(f));
  return result;
}

/** Une saisie, et pas seulement « bonjour » ou « hier » : il faut une quantité. */
export function isEntry(parsed: Parsed): boolean {
  return parsed.fields.some((f) => f !== 'farm' && f !== 'date');
}

// ---------------------------------------------------------------------
// Brouillon
// ---------------------------------------------------------------------

export type EntryDraft = {
  farmId: string;
  farmName: string;
  date: string;
  dateLabel?: Parsed['dateLabel'];
  /** Ce qui a été dit, pour la confirmation. */
  heard: { eggs?: number; trays?: number; broken?: number };
  /** `null` : pas d'œufs cités (des cassés seuls ne font pas une collecte). */
  collection: { trays: number; units: number; broken: number } | null;
  mortality: { category: Category; quantity: number } | null;
  feedMentioned: boolean;
  /** Ferme citée inconnue, remplacée par la seule ferme du membre. */
  farmUnknown?: string;
};

export type DraftResult =
  | { kind: 'nothing' }
  | { kind: 'noFarm' }
  | { kind: 'dateRefused'; reason: 'future' | 'invalid' }
  | { kind: 'chooseFarm'; unknown?: string }
  | { kind: 'draft'; draft: EntryDraft };

/**
 * Le résultat de l'analyse devient une saisie à confirmer. `farmId` : la
 * ferme choisie dans la liste, quand le message n'en désignait aucune.
 */
export function toDraft(parsed: Parsed, options: ParseOptions & { farmId?: string }): DraftResult {
  if (!isEntry(parsed)) return { kind: 'nothing' };
  if (parsed.dateRefused) return { kind: 'dateRefused', reason: parsed.dateRefused };
  if (options.farms.length === 0) return { kind: 'noFarm' };

  const chosen = options.farms.find((f) => f.id === (options.farmId ?? parsed.farmId));
  let farm = chosen;
  let farmUnknown: string | undefined;
  if (!farm) {
    if (options.farms.length > 1) return { kind: 'chooseFarm', unknown: parsed.farmUnknown };
    farm = options.farms[0];
    farmUnknown = parsed.farmUnknown;
  }

  const { eggs, trays, broken } = parsed;
  let collection: EntryDraft['collection'] = null;
  if (trays !== undefined || eggs !== undefined) {
    // Alvéoles citées : les œufs sont à l'unité, en plus. Œufs seuls : on
    // remplit les alvéoles de 30, le reste à l'unité.
    collection = trays !== undefined
      ? { trays, units: eggs ?? 0, broken: broken ?? 0 }
      : { trays: Math.floor(eggs! / EGGS_PER_TRAY), units: eggs! % EGGS_PER_TRAY, broken: broken ?? 0 };
    if (collection.trays === 0 && collection.units === 0) collection = null;
  }

  return {
    kind: 'draft',
    draft: {
      farmId: farm.id,
      farmName: farm.name,
      date: parsed.date ?? options.today,
      dateLabel: parsed.date ? parsed.dateLabel : 'aujourd’hui',
      heard: { eggs, trays, broken },
      collection,
      mortality: parsed.deaths ? { category: parsed.deathCategory ?? 'layer', quantity: parsed.deaths } : null,
      feedMentioned: parsed.feed !== undefined,
      ...(farmUnknown ? { farmUnknown } : {}),
    },
  };
}

export function totalEggs(c: { trays: number; units: number }): number {
  return c.trays * EGGS_PER_TRAY + c.units;
}

// ---------------------------------------------------------------------
// Contrôles et confirmation
// ---------------------------------------------------------------------

export type ReviewContext = {
  source: Source;
  transcript: string;
  /** Total de la collecte déjà saisie ce jour-là pour cette ferme, s'il y en a une. */
  existingEggs?: number | null;
  /** Moyenne des collectes des 7 derniers jours, s'il y en a. */
  average7?: number | null;
  /** Effectif présent de la catégorie déclarée morte, s'il est connu. */
  present?: number | null;
  /** La langue de l'échange, français par défaut. */
  locale?: Locale;
};

export type Problem =
  | { kind: 'brokenOverEggs'; broken: number; eggs: number }
  | { kind: 'brokenOnly'; broken: number }
  | { kind: 'existing'; eggs: number }
  | { kind: 'tooManyDeaths'; present: number }
  | { kind: 'aboveAverage'; total: number; average: number }
  | { kind: 'unitsOverTray'; units: number; total: number };

/** Ce qui s'écrira après OUI ; `null` si plus rien ne peut l'être. */
export type Entry = {
  farmId: string;
  farmName: string;
  date: string;
  collection: { trays: number; units: number; broken: number } | null;
  mortality: { category: Category; quantity: number } | null;
};

/**
 * Les contrôles de cohérence. Ceux qui bloquent retirent la partie de la
 * saisie que PostgreSQL refuserait de toute façon ; les autres préviennent.
 */
export function check(draft: EntryDraft, ctx: Omit<ReviewContext, 'source' | 'transcript' | 'locale'>): {
  problems: Problem[];
  entry: Entry | null;
} {
  const problems: Problem[] = [];
  let collection = draft.collection;
  let mortality = draft.mortality;

  if (!collection && (draft.heard.broken ?? 0) > 0) {
    problems.push({ kind: 'brokenOnly', broken: draft.heard.broken! });
  }
  if (collection && ctx.existingEggs != null) {
    problems.push({ kind: 'existing', eggs: ctx.existingEggs });
    collection = null;
  }
  if (collection) {
    const total = totalEggs(collection);
    if (collection.broken > total) {
      problems.push({ kind: 'brokenOverEggs', broken: collection.broken, eggs: total });
      collection = null;
    } else {
      if (draft.heard.trays !== undefined && collection.units >= EGGS_PER_TRAY) {
        problems.push({ kind: 'unitsOverTray', units: collection.units, total });
      }
      if (ctx.average7 && ctx.average7 > 0 && total > 2 * ctx.average7) {
        problems.push({ kind: 'aboveAverage', total, average: Math.round(ctx.average7) });
      }
    }
  }
  if (mortality && ctx.present != null && mortality.quantity > ctx.present) {
    problems.push({ kind: 'tooManyDeaths', present: ctx.present });
    mortality = null;
  }

  const entry = collection || mortality
    ? { farmId: draft.farmId, farmName: draft.farmName, date: draft.date, collection, mortality }
    : null;
  return { problems, entry };
}

/** « 10/12/2026 (hier) » ; en anglais, « 2026-12-10 (yesterday) », comme le menu guidé. */
export function dateText(date: string, label?: Parsed['dateLabel'], locale: Locale = 'fr'): string {
  const [y, m, d] = date.split('-');
  const day = locale === 'en' ? `${y}-${m}-${d}` : `${d}/${m}/${y}`;
  return label ? `${day} (${voiceTexts(locale).dateLabel[label]})` : day;
}

/** La transcription telle qu'on la cite : une ligne, 120 caractères au plus. */
export function shortTranscript(text: string): string {
  const one = text.replace(/\s+/g, ' ').trim();
  return one.length <= TRANSCRIPT_MAX ? one : `${one.slice(0, TRANSCRIPT_MAX - 1)}…`;
}

function lines(draft: EntryDraft, t: VoiceTexts): string[] {
  const out: string[] = [];
  const { eggs, trays, broken } = draft.heard;
  const c = draft.collection;
  if (eggs !== undefined) {
    out.push(trays === undefined && c && c.trays > 0 ? t.lineEggsAsTrays(eggs, c.trays, c.units) : t.lineEggs(eggs));
  }
  if (broken !== undefined) out.push(t.lineBroken(broken));
  if (trays !== undefined) out.push(t.lineTrays(trays));
  if (trays !== undefined && eggs !== undefined && c) out.push(t.lineTotal(totalEggs(c)));
  if (draft.mortality) out.push(t.lineDeaths(draft.mortality.quantity, draft.mortality.category));
  return out;
}

function problemText(p: Problem, draft: EntryDraft, t: VoiceTexts): string {
  switch (p.kind) {
    case 'existing':
      return t.existing(p.eggs);
    case 'brokenOverEggs':
      return t.brokenOverEggs(p.broken, p.eggs);
    case 'brokenOnly':
      return t.brokenOnly;
    case 'tooManyDeaths':
      return t.tooManyDeaths(p.present, draft.mortality?.category ?? 'layer');
    case 'aboveAverage':
      return t.aboveAverage(p.total, p.average);
    case 'unitsOverTray':
      return t.unitsOverTray(p.units, p.total);
  }
}

/**
 * Le message de confirmation, et ce qui s'écrira après OUI. Sans `entry`,
 * le message ne demande rien : il n'y a rien à enregistrer.
 */
export function review(draft: EntryDraft, ctx: ReviewContext): { body: string; entry: Entry | null; problems: Problem[] } {
  const { problems, entry } = check(draft, ctx);
  const locale = ctx.locale ?? 'fr';
  const t = voiceTexts(locale);
  const parts: string[] = [
    t.heard(ctx.source, shortTranscript(ctx.transcript)),
  ];
  if (draft.farmUnknown) parts.push(t.farmUnknownSingle(draft.farmUnknown));
  parts.push(`${t.willRecord(draft.farmName, dateText(draft.date, draft.dateLabel, locale))}\n${lines(draft, t).map((l) => `• ${l}`).join('\n')}`);
  const notes = problems.map((p) => problemText(p, draft, t));
  if (draft.feedMentioned) notes.push(t.feedNotByVoice);
  if (notes.length) parts.push(notes.join('\n'));
  parts.push(entry ? t.askConfirm(ctx.source) : t.nothingToRecord);
  return { body: parts.join('\n\n'), entry, problems };
}

/** Après OUI et l'écriture réussie. */
export function savedText(entry: Entry, dateLabel?: Parsed['dateLabel'], locale: Locale = 'fr'): string {
  const t = voiceTexts(locale);
  const out: string[] = [];
  if (entry.collection) {
    const c = entry.collection;
    out.push(t.savedCollection(c.trays, c.units, totalEggs(c), c.broken));
  }
  if (entry.mortality) out.push(t.lineDeaths(entry.mortality.quantity, entry.mortality.category));
  return `${t.saved}\n${entry.farmName}, ${dateText(entry.date, dateLabel, locale)}\n${out.map((l) => `• ${l}`).join('\n')}`;
}

export function notUnderstood(transcript: string, locale: Locale = 'fr'): string {
  return voiceTexts(locale).notUnderstood(shortTranscript(transcript));
}

// ---------------------------------------------------------------------
// Réponse à une confirmation
// ---------------------------------------------------------------------

// Les deux langues à la fois : « ok » ou « yes » valent pour tout le monde.
const YES = new Set([
  'oui', 'ok', 'okay', 'd accord', 'daccord', 'valider', 'valide', 'oui oui', 'oui merci', 'ok merci',
  'yes', 'yeah', 'yep', 'sure', 'confirm', 'correct', 'yes please', 'ok thanks', 'ok thank you',
]);
const NO = new Set(['non', 'annuler', 'annule', 'non merci', 'no', 'nope', 'cancel', 'no thanks', 'no thank you']);

export function answerOf(text: string): 'yes' | 'no' | null {
  const w = normalizeSpeech(text).replace(/\|/g, ' ').replace(/\s+/g, ' ').trim();
  if (YES.has(w)) return 'yes';
  if (NO.has(w)) return 'no';
  return null;
}
