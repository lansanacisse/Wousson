// La saisie libre et vocale (ADR-056) : le routage, avec des ports simulés.
//
//   cd supabase/tests && npm run test:functions

import type { Action } from './conversation.ts';
import { FARM_CHOICE, freeEntry, type FreeInput, type FreeTurn, type Member, type Pending, type Ports } from './free-entry.ts';
import type { Inbound } from './meta.ts';
import { route } from './support.ts';
import { detectTextLanguage, exchangeLanguage, inboundLanguage } from './language.ts';
import { type Transcription, TranscriptionFailed } from './transcribe.ts';
import { voiceTexts } from './voice-texts.ts';

function egal<T>(obtenu: T, attendu: T, message: string): void {
  if (JSON.stringify(obtenu) !== JSON.stringify(attendu)) {
    throw new Error(`${message} : attendu ${JSON.stringify(attendu)}, obtenu ${JSON.stringify(obtenu)}`);
  }
}

function vrai(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

const NOW = new Date('2026-12-10T10:00:00Z');
const MEMBRE: Member = {
  userId: 'u1',
  organizationId: 'o1',
  locale: 'fr',
  gestures: ['collection', 'mortality'],
  farms: [{ id: 'f1', name: 'Ferme Kindia' }],
  today: '2026-12-10',
};
const DEUX_FERMES: Member = { ...MEMBRE, farms: [{ id: 'f1', name: 'Kindia' }, { id: 'f2', name: 'Mamou' }] };

/** Une base en mémoire : l'attente du numéro, et les lignes écrites par `operation_id`. */
function banc(options: { voice?: boolean; quota?: boolean; transcript?: string | Transcription | Error } = {}) {
  const state = {
    pending: null as Pending | null,
    rows: new Map<string, Action>(),
    downloads: 0,
    transcriptions: 0,
    writes: 0,
    ids: 0,
    logs: [] as string[],
    questions: [] as { text: string; locale: string }[],
  };
  const ports: Ports = {
    now: () => NOW,
    newId: () => `op-${++state.ids}`,
    voiceEnabled: options.voice ?? true,
    takeQuota: () => Promise.resolve(options.quota ?? true),
    download: () => {
      state.downloads++;
      return Promise.resolve({ kind: 'ok', bytes: new Uint8Array([1, 2, 3]), mime: 'audio/ogg' });
    },
    transcribe: () => {
      state.transcriptions++;
      const t = options.transcript ?? '240 œufs 5 cassés';
      if (t instanceof Error) return Promise.reject(t);
      return Promise.resolve(typeof t === 'string' ? { text: t, language: 'fr' as const } : t);
    },
    facts: () => Promise.resolve({ existingEggs: null, average7: null, present: 500 }),
    savePending: (p) => {
      state.pending = p;
      return Promise.resolve();
    },
    deletePending: () => {
      state.pending = null;
      return Promise.resolve();
    },
    write: (actions) => {
      state.writes++;
      // `on conflict (organization_id, operation_id) do nothing`
      for (const a of actions) if (!state.rows.has(a.operationId)) state.rows.set(a.operationId, a);
      return Promise.resolve({ ok: true });
    },
    log: (event, details) => state.logs.push(`${event} ${JSON.stringify(details ?? {})}`),
    ask: (text, locale) => {
      state.questions.push({ text, locale });
      return Promise.resolve(`RÉPONSE ${locale}`);
    },
  };
  return { state, ports };
}

const texte = (text: string, choice?: string): FreeInput => ({
  message: { wamid: 'w', phone: '+224600000000', text, ...(choice ? { choice } : {}) },
  audio: false,
  guidedInProgress: false,
});
const vocal: FreeInput = {
  message: { wamid: 'w', phone: '+224600000000', text: '', choice: '__unsupported' },
  audio: true,
  guidedInProgress: false,
};

function corps(turn: FreeTurn): string {
  if (!turn.handled) throw new Error('le message devait être pris par la saisie libre');
  const [r] = turn.replies;
  return r.body;
}

Deno.test("le vocal d'un numéro inconnu part au support, sans téléchargement", () => {
  const audio: Inbound = { wamid: 'w', phone: '+224600000000', text: '', choice: '__unsupported' };
  egal(route(audio, { linked: false, entryInProgress: false, supportUntil: null, now: NOW }), 'support', 'route');
});

Deno.test('vocal désactivé : une invitation à écrire, rien téléchargé', async () => {
  const { state, ports } = banc({ voice: false });
  const turn = await freeEntry(vocal, null, MEMBRE, ports);
  egal(corps(turn), voiceTexts('fr').voiceOff, 'réponse');
  egal(state.downloads, 0, 'téléchargements');
});

Deno.test('quota dépassé : refusé, rien téléchargé ni transcrit', async () => {
  const { state, ports } = banc({ quota: false });
  egal(corps(await freeEntry(vocal, null, MEMBRE, ports)), voiceTexts('fr').quotaReached, 'réponse');
  egal([state.downloads, state.transcriptions], [0, 0], 'appels');
});

Deno.test('transcription en échec : le message de l’ADR, rien en attente', async () => {
  const { state, ports } = banc({ transcript: new TranscriptionFailed('timeout') });
  egal(corps(await freeEntry(vocal, null, MEMBRE, ports)), voiceTexts('fr').transcriptionFailed, 'réponse');
  egal(state.pending, null, 'attente');
  vrai(state.logs.every((l) => !l.includes('œufs')), 'la transcription ne passe pas au journal');
});

Deno.test('vocal trop long', async () => {
  const { ports } = banc();
  ports.download = () => Promise.resolve({ kind: 'tooLong' });
  egal(corps(await freeEntry(vocal, null, MEMBRE, ports)), voiceTexts('fr').tooLong, 'réponse');
});

Deno.test('vocal compris : rien ne s’écrit sans OUI', async () => {
  const { state, ports } = banc();
  const turn = await freeEntry(vocal, null, MEMBRE, ports);
  vrai(corps(turn).includes('Répondez OUI'), 'la confirmation demande OUI');
  vrai(turn.handled && turn.replacesGuided, 'la saisie remplace la conversation guidée');
  egal(state.writes, 0, 'écritures');
  egal(state.pending?.source, 'voice', 'source');
  egal(state.pending?.expiresAt.getTime(), NOW.getTime() + 30 * 60 * 1000, 'expiration');
});

Deno.test('OUI écrit la collecte et la mortalité, une fois, même rejoué', async () => {
  const { state, ports } = banc({ transcript: 'hier 240 œufs, 5 cassés, 2 mortes' });
  await freeEntry(vocal, null, MEMBRE, ports);
  const attente = state.pending!;

  const turn = await freeEntry(texte('Oui'), attente, MEMBRE, ports);
  vrai(corps(turn).startsWith('Saisie enregistrée'), 'récapitulatif');
  egal(state.pending, null, 'attente supprimée');
  egal(state.rows.size, 2, 'collecte et mortalité');
  const collecte = [...state.rows.values()].find((a) => a.kind === 'collection');
  egal(collecte && { trays: collecte.trays, units: collecte.units }, { trays: 8, units: 0 }, 'collecte');

  // Le même OUI rejoué avec l'attente lue avant sa suppression.
  await freeEntry(texte('oui'), attente, MEMBRE, ports);
  egal(state.rows.size, 2, 'aucune ligne de plus');

  // Un OUI de plus, sans attente : rien ne s'écrit, le menu guidé reprend.
  const encore = await freeEntry(texte('oui'), null, MEMBRE, ports);
  egal(encore.handled, false, 'conversation guidée');
});

Deno.test('le jour cité est celui écrit', async () => {
  const { state, ports } = banc({ transcript: 'hier 240 œufs' });
  let jour = '';
  ports.write = (_actions, day) => {
    jour = day;
    return Promise.resolve({ ok: true });
  };
  await freeEntry(vocal, null, MEMBRE, ports);
  await freeEntry(texte('ok'), state.pending, MEMBRE, ports);
  egal(jour, '2026-12-09', 'date');
});

Deno.test('attente expirée : rien ne s’écrit', async () => {
  const { state, ports } = banc();
  await freeEntry(vocal, null, MEMBRE, ports);
  const expiree = { ...state.pending!, expiresAt: new Date(NOW.getTime() - 1) };
  egal(corps(await freeEntry(texte('OUI'), expiree, MEMBRE, ports)), voiceTexts('fr').expired, 'réponse');
  egal(state.writes, 0, 'écritures');
  egal(state.pending, null, 'attente supprimée');
});

Deno.test('NON annule', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  vrai(state.pending !== null, 'en attente');
  vrai(corps(await freeEntry(texte('non'), state.pending, MEMBRE, ports)).includes('annulé'), 'réponse');
  egal([state.pending, state.writes], [null, 0], 'rien écrit');
});

Deno.test('texte libre reconnu : même confirmation qu’un vocal', async () => {
  const { state, ports } = banc();
  const body = corps(await freeEntry(texte('240 œufs 5 cassés'), null, MEMBRE, ports));
  vrai(body.startsWith('J’ai lu : « 240 œufs 5 cassés »'), body);
  egal(state.pending?.source, 'text', 'source');
});

Deno.test('texte sans quantité : la conversation guidée reprend', async () => {
  const { state, ports } = banc();
  egal((await freeEntry(texte('bonjour'), null, MEMBRE, ports)).handled, false, 'bonjour');
  egal((await freeEntry(texte('28'), null, MEMBRE, ports)).handled, false, '28');
  egal(state.pending, null, 'attente');
});

Deno.test('pendant une conversation guidée, le texte reste à la conversation', async () => {
  const { state, ports } = banc();
  const turn = await freeEntry({ ...texte('240 œufs'), guidedInProgress: true }, null, MEMBRE, ports);
  egal(turn.handled, false, 'conversation guidée');
  egal(state.pending, null, 'attente');
});

// ---------------------------------------------------------------------
// La langue de l'échange : celle du message gagne
// ---------------------------------------------------------------------

const PROFIL_EN: Member = { ...MEMBRE, locale: 'en' };

Deno.test('langue : vocal anglais, profil français : transcrit en anglais, réponse en anglais', async () => {
  const { state, ports } = banc({ transcript: { text: 'yesterday 240 eggs, 5 broken, 2 dead layers', language: 'en' } });
  const turn = await freeEntry(vocal, null, MEMBRE, ports);
  const body = corps(turn);
  vrai(body.includes('I heard: “yesterday 240 eggs, 5 broken, 2 dead layers”'), body);
  vrai(body.includes('Eggs: 240') && body.includes('Broken: 5') && body.includes('Deaths: 2 layers'), body);
  vrai(body.includes('2026-12-09 (yesterday)'), body);
  vrai(body.includes('Reply YES'), body);
  vrai(turn.handled && turn.detected === 'en', 'la langue détectée remonte, pour être retenue');
  egal(state.pending?.payload.stage, 'confirm', 'en attente de YES');
  vrai(state.logs.some((l) => l.includes('"langue_detectee":"en"') && l.includes('"langue_reponse":"en"')), state.logs.join('\n'));
  vrai(state.logs.every((l) => !l.includes('yesterday') && !l.includes('dead layers')), 'le texte ne passe pas au journal');

  // « yes » : écrit, et confirmé en anglais.
  const saved = corps(await freeEntry(texte('yes'), state.pending, { ...MEMBRE, locale: 'en' }, ports));
  vrai(saved.startsWith('Entry recorded'), saved);
  egal(state.writes, 1, 'écritures');
});

Deno.test('langue : vocal français, profil anglais : réponse en français', async () => {
  const { ports } = banc({ transcript: { text: 'hier 240 œufs, 5 cassés', language: 'fr' } });
  const turn = await freeEntry(vocal, null, PROFIL_EN, ports);
  const body = corps(turn);
  vrai(body.includes('J’ai entendu') && body.includes('Répondez OUI'), body);
  vrai(turn.handled && turn.detected === 'fr', 'fr détecté');
});

Deno.test('langue : un texte court ambigu suit la dernière langue', async () => {
  for (const ambigu of ['ok', '240', 'OK !', '0']) {
    egal(detectTextLanguage(ambigu), null, `« ${ambigu} » ne dit rien`);
    egal(exchangeLanguage({ detected: detectTextLanguage(ambigu), last: 'en', profile: 'fr' }), 'en', `« ${ambigu} »`);
  }
  egal(exchangeLanguage({ detected: null, last: null, profile: 'en' }), 'en', 'sans dernière : le profil');
  egal(exchangeLanguage({ detected: null, last: null, profile: null }), 'fr', 'sans rien : le français');
  egal(exchangeLanguage({ detected: 'fr', last: 'en', profile: 'en' }), 'fr', 'le message gagne');
  egal(detectTextLanguage('240 eggs, 5 broken'), 'en', 'texte anglais');
  egal(detectTextLanguage('240 œufs, 5 cassés'), 'fr', 'texte français');

  // « ok » à une saisie en attente, dernière langue anglaise : réponse en anglais.
  const { state, ports } = banc({ transcript: { text: '240 eggs', language: 'en' } });
  await freeEntry(vocal, null, MEMBRE, ports);
  const locale = exchangeLanguage({ detected: inboundLanguage({ text: 'ok' }, false, false), last: 'en', profile: 'fr' });
  const saved = corps(await freeEntry(texte('ok'), state.pending, { ...MEMBRE, locale }, ports));
  vrai(saved.startsWith('Entry recorded'), saved);
});

Deno.test('langue : un bouton suit la dernière langue', async () => {
  egal(inboundLanguage({ text: 'Mamou', choice: `${FARM_CHOICE}f2` }, false, false), null, 'un bouton ne dit rien');
  egal(inboundLanguage({ text: '' }, true, false), null, 'un vocal se décide chez Whisper');
  egal(inboundLanguage({ text: 'WOUSSON ABCD2345' }, false, true), null, 'un code de liaison non plus');

  const { state, ports } = banc({ transcript: { text: '240 eggs', language: 'en' } });
  const list = await freeEntry(vocal, null, DEUX_FERMES, ports);
  vrai(list.handled && list.replies[0].kind === 'list' && list.replies[0].body.includes('Which farm?'), JSON.stringify(list));
  const locale = exchangeLanguage({ detected: inboundLanguage({ text: 'Mamou', choice: `${FARM_CHOICE}f2` }, false, false), last: 'en', profile: 'fr' });
  const body = corps(await freeEntry(texte('Mamou', `${FARM_CHOICE}f2`), state.pending, { ...DEUX_FERMES, locale }, ports));
  vrai(body.includes('I will record for Mamou') && body.includes('Reply YES'), body);
});

Deno.test('langue : transcription en échec, le message dans la dernière langue', async () => {
  const { state, ports } = banc({ transcript: new TranscriptionFailed('http', 503) });
  const locale = exchangeLanguage({ detected: inboundLanguage({ text: '' }, true, false), last: 'en', profile: 'fr' });
  egal(corps(await freeEntry(vocal, null, { ...MEMBRE, locale }, ports)), voiceTexts('en').transcriptionFailed, 'réponse');
  vrai(state.logs.some((l) => l.includes('"langue_reponse":"en"')), state.logs.join('\n'));
});

Deno.test('langue : un texte anglais se comprend et se confirme en anglais', async () => {
  const { state, ports } = banc();
  const locale = exchangeLanguage({ detected: detectTextLanguage('two hundred and forty eggs, five broken'), last: null, profile: 'fr' });
  egal(locale, 'en', 'langue');
  const body = corps(await freeEntry(texte('two hundred and forty eggs, five broken'), null, { ...MEMBRE, locale }, ports));
  vrai(body.includes('I read:') && body.includes('Eggs: 240') && body.includes('Broken: 5'), body);
  egal(state.pending?.payload.stage, 'confirm', 'en attente');
});

Deno.test('sans le bloc Collecte : pas de saisie, mais les questions passent', async () => {
  const { state, ports } = banc();
  const sans = { ...MEMBRE, gestures: [] };
  egal((await freeEntry(texte('240 œufs'), null, sans, ports)).handled, false, 'texte');
  vrai(corps(await freeEntry(vocal, null, sans, ports)).includes('Votre rôle'), 'un vocal de saisie est refusé');
  egal(state.writes, 0, 'écritures');
  egal(state.pending, null, 'attente');
  egal(corps(await freeEntry(texte('combien d’œufs hier ?'), null, sans, ports)), 'RÉPONSE fr', 'question écrite');
  const parle = banc({ transcript: { text: 'combien de pondeuses ?', language: 'fr' } });
  egal(corps(await freeEntry(vocal, null, sans, parle.ports)), 'RÉPONSE fr', 'question dictée');
});

// ---------------------------------------------------------------------
// Les questions (ADR-065) : elles passent avant la saisie
// ---------------------------------------------------------------------

Deno.test('question : en texte, en français et en anglais, avant la saisie', async () => {
  const { state, ports } = banc();
  egal(corps(await freeEntry(texte('combien d’œufs cette semaine ?'), null, MEMBRE, ports)), 'RÉPONSE fr', 'fr');
  egal(corps(await freeEntry(texte('how many eggs yesterday?'), null, { ...MEMBRE, locale: 'en' }, ports)), 'RÉPONSE en', 'en');
  egal(state.pending, null, 'rien en attente');
  egal(state.writes, 0, 'rien écrit');
});

Deno.test('question : en vocal, dans la langue détectée', async () => {
  const anglais = banc({ transcript: { text: 'what was the laying rate last week', language: 'en' } });
  const turn = await freeEntry(vocal, null, MEMBRE, anglais.ports);
  egal(corps(turn), 'RÉPONSE en', 'réponse');
  vrai(turn.handled && turn.detected === 'en', 'la langue détectée est retenue');
  egal(anglais.state.questions[0].text, 'what was the laying rate last week', 'le texte transcrit part tel quel');
  vrai(anglais.state.logs.every((l) => !l.includes('laying rate')), 'le texte ne passe pas au journal');
  const francais = banc({ transcript: { text: 'combien de cassés le mois dernier', language: 'fr' } });
  egal(corps(await freeEntry(vocal, null, MEMBRE, francais.ports)), 'RÉPONSE fr', 'fr');
});

Deno.test('question : une saisie avec un point d’interrogation reste une saisie', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs ?'), null, MEMBRE, ports);
  egal(state.questions.length, 0, 'pas une question');
  egal(state.pending?.payload.stage, 'confirm', 'saisie en attente');
});

Deno.test('question : pendant une saisie guidée ou une attente de OUI, elle répond sans rien défaire', async () => {
  const { state, ports } = banc();
  const guidee = await freeEntry({ ...texte('combien de pondeuses ?'), guidedInProgress: true }, null, MEMBRE, ports);
  vrai(guidee.handled && !guidee.replacesGuided, 'la conversation guidée reste');
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  const attente = state.pending;
  egal(corps(await freeEntry(texte('quel taux de ponte hier ?'), attente, MEMBRE, ports)), 'RÉPONSE fr', 'réponse');
  egal(state.pending, attente, 'l’attente reste');
  vrai(corps(await freeEntry(texte('oui'), state.pending, MEMBRE, ports)).startsWith('Saisie enregistrée'), 'OUI enregistre toujours');
});

Deno.test('plusieurs fermes sans citation : la liste, puis la confirmation', async () => {
  const { state, ports } = banc();
  const turn = await freeEntry(texte('240 œufs'), null, DEUX_FERMES, ports);
  vrai(turn.handled && turn.replies[0].kind === 'list', 'liste des fermes');
  egal(state.pending?.farmId, null, 'ferme à choisir');

  egal(corps(await freeEntry(texte('oui'), state.pending, DEUX_FERMES, ports)).includes('Pour quelle ferme'), true, 'OUI redemande');
  egal(state.writes, 0, 'écritures');

  const choix = await freeEntry(texte('Mamou', `${FARM_CHOICE}f2`), state.pending, DEUX_FERMES, ports);
  vrai(corps(choix).includes('Je vais enregistrer pour Mamou'), corps(choix));
  egal(state.pending?.farmId, 'f2', 'ferme choisie');
});

Deno.test('une nouvelle saisie remplace l’attente', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  await freeEntry(texte('300 œufs'), state.pending, MEMBRE, ports);
  egal(state.pending?.payload.stage === 'confirm' && state.pending.payload.entry.collection?.trays, 10, '300 œufs');
});

Deno.test('attente vivante et texte quelconque : le rappel, pas le menu', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  egal(corps(await freeEntry(texte('bonjour'), state.pending, MEMBRE, ports)), voiceTexts('fr').askConfirm('text'), 'rappel');
});

Deno.test('collecte existante : seule la mortalité reste à confirmer', async () => {
  const { state, ports } = banc();
  ports.facts = () => Promise.resolve({ existingEggs: 230, average7: null, present: 500 });
  await freeEntry(texte('240 œufs 2 morts'), null, MEMBRE, ports);
  await freeEntry(texte('oui'), state.pending, MEMBRE, ports);
  egal([...state.rows.values()].map((a) => a.kind), ['mortality'], 'mortalité seule');
});

Deno.test('cassés au-delà des œufs : pas de OUI demandé, rien en attente', async () => {
  const { state, ports } = banc();
  const body = corps(await freeEntry(texte('20 œufs 25 cassés'), null, MEMBRE, ports));
  vrai(body.includes('Rien ne peut être enregistré'), body);
  egal(state.pending, null, 'attente');
});

Deno.test('une date future est refusée', async () => {
  const { state, ports } = banc();
  egal(corps(await freeEntry(texte('demain 240 œufs'), null, MEMBRE, ports)), voiceTexts('fr').futureDate, 'réponse');
  egal(state.pending, null, 'attente');
});

Deno.test('écriture refusée : l’attente reste, un nouvel OUI réessaie', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  ports.write = () => Promise.resolve({ ok: false, text: 'Rien n’a été enregistré : mois clos.' });
  egal(corps(await freeEntry(texte('oui'), state.pending, MEMBRE, ports)), 'Rien n’a été enregistré : mois clos.', 'réponse');
  vrai(state.pending !== null, 'attente gardée');
});

Deno.test('collecte déjà enregistrée au OUI : l’attente part, un nouvel OUI n’écrit rien', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  const deja = 'Rien n’a été enregistré : la collecte de ce jour est déjà enregistrée.';
  let essais = 0;
  ports.write = () => {
    essais++;
    return Promise.resolve({ ok: false, text: deja, alreadySaved: true });
  };
  const attente = state.pending;
  egal(corps(await freeEntry(texte('oui'), attente, MEMBRE, ports)), deja, 'réponse');
  egal(state.pending, null, 'attente supprimée');
  egal((await freeEntry(texte('oui'), state.pending, MEMBRE, ports)).handled, false, 'plus rien à confirmer');
  egal(essais, 1, 'une seule tentative');
});

Deno.test('l’attente d’un autre compte est ignorée et effacée', async () => {
  const { state, ports } = banc();
  await freeEntry(texte('240 œufs'), null, MEMBRE, ports);
  const autre = { ...MEMBRE, userId: 'u2' };
  egal((await freeEntry(texte('oui'), state.pending, autre, ports)).handled, false, 'pas de OUI pour un autre');
  egal([state.pending, state.writes], [null, 0], 'rien écrit');
});
