// Un refus du serveur dans la langue de l'échange (ADR-056).
//
// Même règle que l'application (`server_messages.dart`) : en français, le
// message passe tel quel ; en anglais, il est reconnu et traduit, ses
// valeurs reportées dans le même ordre. Un message inconnu ne passe jamais
// en français à un anglophone : il devient `null`, et l'appelant dit
// qu'il n'a pas pu enregistrer.

import { SERVER_MESSAGES } from '../server-messages.generated.ts';
import type { Locale } from './texts.ts';

const escape = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/** `%` devient une capture ; l'initiale se compare sans la casse, comme dans l'application. */
function pattern(fr: string): RegExp {
  const body = fr.split('%').map(escape).join('(.+?)');
  const first = fr[0] ?? '';
  const lower = first.toLowerCase();
  const upper = first.toUpperCase();
  if (lower === upper) return new RegExp(`^${body}$`, 's');
  return new RegExp(`^[${escape(lower)}${escape(upper)}]${body.slice(escape(first).length)}$`, 's');
}

const PATTERNS = SERVER_MESSAGES.map(([fr, en]) => ({ re: pattern(fr), en }));

export function translateServerMessage(message: string, locale: Locale): string | null {
  if (locale === 'fr') return message;
  const text = message.trim();
  for (const { re, en } of PATTERNS) {
    const match = re.exec(text);
    if (!match) continue;
    let i = 0;
    return en.replace(/%/g, () => match[++i] ?? '');
  }
  return null;
}
