// La saisie libre d'un membre relié (ADR-056) : un vocal, ou un texte tapé
// hors du menu, compris par `parsePonte`, mis en attente, puis écrit après
// OUI. Sans réseau ni base : le webhook fournit les `Ports`.
//
// Rien ne s'écrit sans OUI. Les `operation_id` sont tirés à la mise en
// attente : un OUI rejoué réécrit les mêmes, et la base n'en garde qu'un.

import type { Action, Gesture } from './conversation.ts';
import type { Inbound, Outbound } from './meta.ts';
import {
  answerOf,
  isEntry,
  notUnderstood,
  parsePonte,
  review,
  savedText,
  shortTranscript,
  toDraft,
  type Entry,
  type EntryDraft,
  type FarmRef,
  type Parsed,
  type ReviewContext,
  type Source,
} from './parse-ponte.ts';
import { isQuestion } from './ask.ts';
import { type Transcription, TranscriptionFailed } from './transcribe.ts';
import { texts, type Locale } from './texts.ts';
import { PENDING_TTL_MS, type Download } from './voice.ts';
import { voiceTexts } from './voice-texts.ts';

/** Identifiant d'une ligne de la liste des fermes, propre à la saisie libre. */
export const FARM_CHOICE = 'entry-farm:';

const LIST_MAX = 10;
const TRANSCRIPT_STORED_MAX = 4000;

export type OperationIds = { collection: string; mortality: string };

export type PendingPayload =
  | { stage: 'farm'; parsed: Parsed }
  | { stage: 'confirm'; draft: EntryDraft; entry: Entry; operationIds: OperationIds };

/** Une ligne de `whatsapp_pending_entries`, lue avant la purge. */
export type Pending = {
  userId: string;
  organizationId: string;
  farmId: string | null;
  payload: PendingPayload;
  transcript: string;
  source: Source;
  expiresAt: Date;
};

export type Member = {
  userId: string;
  organizationId: string;
  /**
   * La langue de l'échange pour ce message : celle du texte, sinon la
   * dernière du membre, sinon son profil. Un vocal la remplace par celle
   * que Whisper détecte.
   */
  locale: Locale;
  gestures: Gesture[];
  farms: FarmRef[];
  /** `YYYY-MM-DD`, dans le fuseau de l'organisation. */
  today: string;
};

export type Facts = Omit<ReviewContext, 'source' | 'transcript'>;

/** `alreadySaved` : la collecte du jour existe déjà, un nouvel OUI échouerait pareil. */
export type WriteResult = { ok: true } | { ok: false; text: string; alreadySaved?: boolean };

export type Ports = {
  now: () => Date;
  newId: () => string;
  /** `voiceInputEnabled()` : sinon rien n'est téléchargé. */
  voiceEnabled: boolean;
  takeQuota: () => Promise<boolean>;
  download: () => Promise<Download>;
  transcribe: (audio: Uint8Array, mime: string) => Promise<Transcription>;
  /** Collecte existante, moyenne sur 7 jours, effectif : lus au nom du membre. */
  facts: (draft: EntryDraft) => Promise<Facts>;
  /** Remplace l'attente du numéro. */
  savePending: (pending: Pending) => Promise<void>;
  deletePending: () => Promise<void>;
  /** Une seule transaction, au nom du membre. */
  write: (actions: Action[], day: string) => Promise<WriteResult>;
  /** La réponse à une question sur ses chiffres (ADR-065), au nom du membre. */
  ask: (text: string, locale: Locale) => Promise<string>;
  /** Jamais la transcription ni le numéro. */
  log: (event: string, details?: Record<string, unknown>) => void;
};

export type FreeInput = {
  message: Inbound;
  /** Un message audio (`audioMessages`), et pas une image ou une position. */
  audio: boolean;
  /** Une conversation guidée (ADR-052) en cours et non expirée. */
  guidedInProgress: boolean;
};

export type FreeTurn =
  | { handled: false }
  | {
    handled: true;
    replies: Outbound[];
    /** Une saisie est en attente : la conversation guidée en cours s'arrête. */
    replacesGuided: boolean;
    /** La langue que Whisper a détectée dans un vocal ; la réponse la suit. */
    detected?: Locale | null;
  };

const text = (body: string): Outbound => ({ kind: 'text', body });
const answer = (body: string | Outbound, replacesGuided = false): FreeTurn => ({
  handled: true,
  replies: [typeof body === 'string' ? text(body) : body],
  replacesGuided,
});

/** Ce qui s'écrit après OUI : la collecte, puis la mortalité, sans cause. */
export function entryActions(entry: Entry, ids: OperationIds): Action[] {
  const out: Action[] = [];
  if (entry.collection) {
    out.push({ kind: 'collection', farmId: entry.farmId, farmName: entry.farmName, ...entry.collection, operationId: ids.collection });
  }
  if (entry.mortality) {
    out.push({
      kind: 'mortality',
      farmId: entry.farmId,
      farmName: entry.farmName,
      category: entry.mortality.category,
      quantity: entry.mortality.quantity,
      cause: null,
      operationId: ids.mortality,
    });
  }
  return out;
}

/**
 * La saisie libre, si elle prend ce message ; `handled: false` rend la main
 * à la conversation guidée, inchangée.
 */
export async function freeEntry(input: FreeInput, pending: Pending | null, member: Member, ports: Ports): Promise<FreeTurn> {
  const own = pending && pending.userId === member.userId && pending.organizationId === member.organizationId
    ? pending
    : null;
  if (pending && !own) await ports.deletePending();
  const live = own && own.expiresAt.getTime() > ports.now().getTime() ? own : null;

  if (input.audio) return await voice(member, ports);
  const L = member.locale;

  const { message } = input;
  const farmChoice = message.choice?.startsWith(FARM_CHOICE) ? message.choice.slice(FARM_CHOICE.length) : null;
  const reply = farmChoice !== null ? 'farm' : answerOf(message.text);

  // Une question passe avant la saisie, même guidée ou en attente de OUI,
  // qui restent intactes (ADR-065). Tout membre peut demander.
  if (!message.choice && !(own && reply) && asks(message.text, member)) {
    return answer(await ports.ask(message.text, L));
  }
  if (input.guidedInProgress) return { handled: false };

  if (own && reply) {
    if (!live) {
      await ports.deletePending();
      return answer(voiceTexts(L).expired);
    }
    if (reply === 'no') {
      await ports.deletePending();
      return answer(texts(L).cancelled);
    }
    if (reply === 'farm') {
      if (live.payload.stage !== 'farm') return answer(voiceTexts(L).askConfirm(live.source));
      const parsed = live.payload.parsed;
      if (!member.farms.some((f) => f.id === farmChoice)) return answer(farmList(member, live.source, live.transcript, parsed));
      return await propose(parsed, live.source, live.transcript, member, ports, farmChoice!);
    }
    if (live.payload.stage === 'farm') return answer(farmList(member, live.source, live.transcript, live.payload.parsed));
    return await confirm(live, ports, L);
  }

  if (!member.gestures.includes('collection')) return { handled: false };
  const parsed = parsePonte(message.text, { today: member.today, farms: member.farms, locale: L });
  if (isEntry(parsed)) return await propose(parsed, 'text', message.text, member, ports);

  // Une attente vivante garde la main : le membre répond OUI ou NON.
  if (live) {
    return answer(
      live.payload.stage === 'farm'
        ? farmList(member, live.source, live.transcript, live.payload.parsed)
        : voiceTexts(L).askConfirm(live.source),
    );
  }
  return { handled: false };
}

async function confirm(live: Pending, ports: Ports, locale: Locale): Promise<FreeTurn> {
  if (live.payload.stage !== 'confirm') return answer(voiceTexts(locale).askConfirm(live.source));
  const { draft, entry, operationIds } = live.payload;
  const written = await ports.write(entryActions(entry, operationIds), entry.date);
  ports.log('saisie libre', { résultat: written.ok ? 'enregistrée' : 'refusée', source: live.source });
  // Un autre échec garde l'attente : un nouvel OUI réessaie avec les mêmes identifiants.
  if (!written.ok) {
    if (written.alreadySaved) await ports.deletePending();
    return answer(written.text);
  }
  await ports.deletePending();
  return answer(savedText(entry, draft.dateLabel, locale));
}

/** Une question, et pas une saisie : « 240 œufs ? » reste une saisie. */
function asks(text: string, member: Member, locale: Locale = member.locale): boolean {
  const entry = isEntry(parsePonte(text, { today: member.today, farms: member.farms, locale }));
  return isQuestion(text, locale, entry);
}

async function voice(member: Member, ports: Ports): Promise<FreeTurn> {
  // Avant la transcription, la langue est celle du membre : dernière, sinon profil.
  // Le bloc Collecte se vérifie après : un vocal peut être une question (ADR-065).
  const before = voiceTexts(member.locale);
  if (!ports.voiceEnabled) return answer(before.voiceOff);
  if (!(await ports.takeQuota())) {
    ports.log('vocal refusé', { raison: 'quota', langue_reponse: member.locale });
    return answer(before.quotaReached);
  }

  let audio: Download;
  try {
    audio = await ports.download();
  } catch {
    ports.log('vocal non téléchargé', { langue_reponse: member.locale });
    return answer(before.transcriptionFailed);
  }
  if (audio.kind === 'tooLong') return answer(before.tooLong);
  if (audio.kind === 'unsupported') return answer(before.unsupportedAudio);

  let heard: Transcription;
  try {
    heard = await ports.transcribe(audio.bytes, audio.mime);
  } catch (error) {
    ports.log('transcription impossible', {
      raison: error instanceof TranscriptionFailed ? error.reason : 'inconnue',
      ...(error instanceof TranscriptionFailed && error.status ? { http: error.status } : {}),
      langue_reponse: member.locale,
    });
    return answer(before.transcriptionFailed);
  }

  // La langue du vocal gagne ; ni français ni anglais : celle du membre.
  const locale = heard.language ?? member.locale;
  const spoken = { ...member, locale };
  if (asks(heard.text, member, locale)) {
    ports.log('vocal transcrit', { genre: 'question', langue_detectee: heard.language ?? 'autre', langue_reponse: locale });
    return { handled: true, replies: [text(await ports.ask(heard.text, locale))], replacesGuided: false, detected: heard.language };
  }
  if (!member.gestures.includes('collection')) {
    return { handled: true, replies: [text(texts(locale).noRight)], replacesGuided: false, detected: heard.language };
  }
  const parsed = parsePonte(heard.text, { today: member.today, farms: member.farms, locale });
  ports.log('vocal transcrit', {
    champs: parsed.fields,
    langue_detectee: heard.language ?? 'autre',
    langue_reponse: locale,
  });
  const turn = isEntry(parsed)
    ? await propose(parsed, 'voice', heard.text, spoken, ports)
    : answer(notUnderstood(heard.text, locale));
  return turn.handled ? { ...turn, detected: heard.language } : turn;
}

/** Le brouillon, ses contrôles, la mise en attente et la confirmation. */
async function propose(
  parsed: Parsed,
  source: Source,
  transcript: string,
  member: Member,
  ports: Ports,
  farmId?: string,
): Promise<FreeTurn> {
  const L = member.locale;
  const result = toDraft(parsed, { today: member.today, farms: member.farms, farmId });
  const stored = transcript.slice(0, TRANSCRIPT_STORED_MAX);
  const base = {
    userId: member.userId,
    organizationId: member.organizationId,
    transcript: stored,
    source,
    expiresAt: new Date(ports.now().getTime() + PENDING_TTL_MS),
  };
  switch (result.kind) {
    case 'nothing':
      return answer(notUnderstood(transcript, L));
    case 'noFarm':
      return answer(texts(L).noFarm);
    case 'dateRefused':
      return answer(result.reason === 'future' ? voiceTexts(L).futureDate : voiceTexts(L).invalidDate);
    case 'chooseFarm':
      await ports.savePending({ ...base, farmId: null, payload: { stage: 'farm', parsed } });
      return answer(farmList(member, source, transcript, parsed), true);
    case 'draft': {
      const facts = await ports.facts(result.draft);
      const { body, entry } = review(result.draft, { source, transcript, ...facts, locale: L });
      if (!entry) {
        await ports.deletePending();
        return answer(body);
      }
      await ports.savePending({
        ...base,
        farmId: result.draft.farmId,
        payload: {
          stage: 'confirm',
          draft: result.draft,
          entry,
          operationIds: { collection: ports.newId(), mortality: ports.newId() },
        },
      });
      return answer(body, true);
    }
  }
}

function farmList(member: Member, source: Source, transcript: string, parsed: Parsed): Outbound {
  const L = member.locale;
  return {
    kind: 'list',
    body: `${voiceTexts(L).heard(source, shortTranscript(transcript))}\n\n${voiceTexts(L).chooseFarm(parsed.farmUnknown)}`,
    button: texts(L).farmsButton,
    rows: member.farms.slice(0, LIST_MAX).map((f) => ({ id: `${FARM_CHOICE}${f.id}`, title: f.name })),
  };
}
