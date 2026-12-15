// La langue de l'échange (ADR-056) : celle du message gagne.
//
// Un vocal porte la langue que Whisper a détectée ; un texte, celle que ses
// mots désignent. Un message qui n'en dit rien (« ok », « 240 », un bouton)
// prend la dernière langue du membre, sinon celle de son profil, sinon le
// français. La langue du profil, dans l'application, ne change jamais ici.

import type { Locale } from './texts.ts';

/** Minuscules, sans accents ; seuls restent les mots. */
function words(text: string): string[] {
  return text
    .replace(/[œŒ]/g, 'oe')
    .normalize('NFD')
    .replace(/\p{M}/gu, '')
    .toLowerCase()
    .split(/[^a-z]+/)
    .filter((w) => w.length > 1);
}

// Des mots qui n'appartiennent qu'à une langue. Ceux que les deux emploient
// (« ok », « menu », « stop », « total », « six », « hello », « code »)
// n'y sont pas : ils ne disent rien.
const FR = new Set([
  'oeuf', 'oeufs', 'casse', 'casses', 'cassee', 'cassees', 'alveole', 'alveoles', 'plateau', 'plateaux',
  'mort', 'morte', 'morts', 'mortes', 'mortalite', 'aliment', 'aliments', 'sac', 'sacs',
  'poussin', 'poussins', 'pondeuse', 'pondeuses', 'poule', 'poules', 'ferme', 'fermes',
  'hier', 'aujourd', 'aujourdhui', 'demain', 'et', 'le', 'la', 'les', 'de', 'des', 'du', 'un', 'une',
  'deux', 'trois', 'quatre', 'cinq', 'huit', 'neuf', 'dix', 'onze', 'douze', 'vingt', 'trente', 'quarante',
  'cinquante', 'soixante', 'cent', 'cents', 'mille', 'oui', 'non', 'bonjour', 'bonsoir', 'salut', 'merci',
  'annuler', 'je', 'ai', 'nous', 'avons', 'pour', 'avec', 'est', 'sont', 'combien', 'tarif', 'tarifs',
  'prix', 'facture', 'factures', 'abonnement', 'aide', 'parler', 'equipe', 'lier', 'compte', 'resilier',
  'ramasse', 'ramasses', 'collecte', 'ce', 'matin', 'soir', 'il', 'mon', 'ma', 'mes', 'votre', 'quoi',
]);

const EN = new Set([
  'egg', 'eggs', 'broken', 'cracked', 'tray', 'trays', 'crate', 'crates', 'dead', 'died', 'death', 'deaths',
  'mortality', 'feed', 'bag', 'bags', 'sack', 'sacks', 'chick', 'chicks', 'layer', 'layers', 'hen', 'hens',
  'farm', 'farms', 'yesterday', 'today', 'tomorrow', 'and', 'the', 'of', 'one', 'two', 'three', 'four',
  'five', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve', 'twenty', 'thirty', 'forty', 'fifty',
  'sixty', 'hundred', 'thousand', 'yes', 'no', 'hi', 'thanks', 'thank', 'cancel', 'we', 'have', 'has',
  'for', 'with', 'is', 'are', 'how', 'much', 'price', 'prices', 'pricing', 'invoice', 'invoices',
  'subscription', 'help', 'talk', 'team', 'link', 'account', 'refund', 'collected', 'picked', 'laid',
  'this', 'morning', 'evening', 'my', 'your', 'what', 'please', 'good',
]);

/**
 * `fr` ou `en` quand les mots le disent, `null` sinon. Un mot d'une seule
 * langue suffit, à condition que l'autre n'en ait pas autant.
 */
export function detectTextLanguage(text: string): Locale | null {
  let fr = 0;
  let en = 0;
  for (const w of words(text)) {
    if (FR.has(w)) fr++;
    if (EN.has(w)) en++;
  }
  if (fr > en) return 'fr';
  if (en > fr) return 'en';
  return null;
}

/** Ce que Whisper rend dans `language` : « english », « French », « en »… */
export function whisperLanguage(value: unknown): Locale | null {
  const v = String(value ?? '').trim().toLowerCase();
  if (v === 'fr' || v === 'french' || v === 'francais' || v === 'français') return 'fr';
  if (v === 'en' || v === 'english') return 'en';
  return null;
}

/** La langue du message, sinon la dernière, sinon le profil, sinon le français. */
export function exchangeLanguage(input: {
  detected: Locale | null;
  last: Locale | null;
  profile: Locale | null;
}): Locale {
  return input.detected ?? input.last ?? input.profile ?? 'fr';
}

export function asLocale(value: unknown): Locale | null {
  return value === 'fr' || value === 'en' ? value : null;
}

/**
 * La langue que dit un message reçu, avant toute transcription. Un vocal se
 * décide chez Whisper ; un bouton, une image ou un code de liaison ne disent
 * rien.
 */
export function inboundLanguage(message: { text: string; choice?: string }, audio: boolean, linkCode: boolean): Locale | null {
  if (audio || linkCode || message.choice) return null;
  return detectTextLanguage(message.text);
}
