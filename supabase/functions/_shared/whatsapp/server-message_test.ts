// Les refus du serveur dans la langue de l'échange (ADR-056).
//
//   cd supabase/tests && npm run test:functions

import { translateServerMessage } from './server-message.ts';

function egal<T>(obtenu: T, attendu: T, message: string): void {
  if (JSON.stringify(obtenu) !== JSON.stringify(attendu)) {
    throw new Error(`${message} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

Deno.test('refus : en français, tel quel', () => {
  egal(translateServerMessage('Période close : décembre 2026 est clôturé', 'fr'), 'Période close : décembre 2026 est clôturé', 'fr');
});

Deno.test('refus : en anglais, traduit avec ses valeurs, initiale sans casse', () => {
  const fr = "Période close : 2026-11 est clôturé pour cette ferme, plus aucune saisie ni correction n'y entre";
  const en = translateServerMessage(fr, 'en');
  egal(en?.startsWith('Period closed: 2026-11 is closed for this farm'), true, String(en));
  egal(translateServerMessage('authentification requise', 'en'), 'Sign-in required', 'ancienne écriture en minuscule');
});

Deno.test('refus : inconnu, jamais en français à un anglophone', () => {
  egal(translateServerMessage('Un refus que personne ne connaît', 'en'), null, 'inconnu');
});
