// La transcription d'un vocal (ADR-056), derrière une interface.
//
// Le seul fichier qui nomme un fournisseur de transcription. Il ne journalise
// ni l'audio, ni le texte, ni la clé : l'erreur ne porte qu'une raison et un
// statut HTTP.

import { whisperLanguage } from './language.ts';
import type { Locale } from './texts.ts';

/**
 * Le texte tel qu'il a été dit, jamais traduit, et la langue que Whisper y a
 * détectée (`null` : ni français ni anglais, ou rien de rendu). Aucune
 * langue n'est imposée : imposer `fr` fait traduire un vocal anglais.
 */
export type Transcription = { text: string; language: Locale | null };

export type Transcriber = (audio: Uint8Array, mime: string) => Promise<Transcription>;

export type TranscriptionReason = 'config' | 'timeout' | 'http' | 'network' | 'empty';

export class TranscriptionFailed extends Error {
  constructor(readonly reason: TranscriptionReason, readonly status?: number) {
    super(`transcription impossible : ${reason}${status ? ` (${status})` : ''}`);
    this.name = 'TranscriptionFailed';
  }
}

type Provider = { baseUrl: string; model: string };

/** Même API (`/audio/transcriptions`), autre adresse et autre modèle. */
export const PROVIDERS: Record<string, Provider> = {
  openai: { baseUrl: 'https://api.openai.com/v1', model: 'whisper-1' },
  groq: { baseUrl: 'https://api.groq.com/openai/v1', model: 'whisper-large-v3' },
};

export const TRANSCRIPTION_TIMEOUT_MS = 20_000;

/** Whisper reconnaît le format au nom du fichier. */
const EXTENSIONS: Record<string, string> = {
  'audio/ogg': 'ogg',
  'audio/opus': 'ogg',
  'audio/mpeg': 'mp3',
  'audio/mp4': 'm4a',
  'audio/m4a': 'm4a',
  'audio/wav': 'wav',
  'audio/webm': 'webm',
};

/** `audio/ogg; codecs=opus` devient `audio/ogg`. */
export function baseMime(mime: string): string {
  return mime.split(';')[0].trim().toLowerCase();
}

export function isTranscribable(mime: string): boolean {
  return baseMime(mime) in EXTENSIONS;
}

/** Ce qu'une tentative laisse au journal : jamais la clé, le texte ni le numéro. */
export type TranscriptionLog = {
  fournisseur: string;
  secours: boolean;
  /** Absente tant que rien n'est transcrit ; `autre` : ni fr ni en. */
  langue_detectee?: Locale | 'autre';
  issue: 'transcrit' | TranscriptionReason;
  http?: number;
  /** Pourquoi le secours est tenté ou non. */
  nature?: 'passagère' | 'audio refusé' | 'clé refusée' | 'autre';
  secoursConfigure?: boolean;
};

type Options = {
  env?: (name: string) => string | undefined;
  fetch?: typeof fetch;
  timeoutMs?: number;
  log?: (entry: TranscriptionLog) => void;
};

type Configured = Provider & { name: string; key: string };

function configured(name: string | undefined, key: string | undefined): Configured | null {
  const provider = PROVIDERS[(name ?? '').toLowerCase()];
  return provider && key ? { ...provider, name: name!.toLowerCase(), key } : null;
}

/** 429, 5xx, délai, réseau : un autre fournisseur peut réussir. */
export function isTransient(error: TranscriptionFailed): boolean {
  if (error.reason === 'timeout' || error.reason === 'network') return true;
  return error.reason === 'http' && (error.status === 429 || (error.status ?? 0) >= 500);
}

function natureOf(error: TranscriptionFailed): TranscriptionLog['nature'] {
  if (isTransient(error)) return 'passagère';
  if (error.reason === 'http' && (error.status === 401 || error.status === 403)) return 'clé refusée';
  if (error.reason === 'empty' || (error.reason === 'http' && error.status !== undefined && error.status < 500)) {
    return 'audio refusé';
  }
  return 'autre';
}

/**
 * `STT_PROVIDER` (openai par défaut, groq) et `STT_API_KEY` : le principal.
 * `STT_FALLBACK_PROVIDER` et `STT_FALLBACK_API_KEY`, facultatifs : le secours,
 * tenté une fois, sur une erreur passagère du principal seulement. Un audio
 * refusé le serait aussi ailleurs, une clé refusée se corrige à la main.
 */
export function transcriberFromEnv(options: Options = {}): Transcriber {
  const env = options.env ?? ((name: string) => Deno.env.get(name));
  const doFetch = options.fetch ?? fetch;
  const timeoutMs = options.timeoutMs ?? TRANSCRIPTION_TIMEOUT_MS;
  const log = options.log ?? (() => {});
  const primary = configured(env('STT_PROVIDER') || 'openai', env('STT_API_KEY'));
  const fallback = configured(env('STT_FALLBACK_PROVIDER'), env('STT_FALLBACK_API_KEY'));

  return async (audio, mime) => {
    if (!primary) throw new TranscriptionFailed('config');
    try {
      const result = await attempt(primary, audio, mime, doFetch, timeoutMs);
      log({ fournisseur: primary.name, secours: false, langue_detectee: result.language ?? 'autre', issue: 'transcrit' });
      return result;
    } catch (error) {
      if (!(error instanceof TranscriptionFailed)) throw error;
      const nature = natureOf(error);
      log({
        fournisseur: primary.name,
        secours: false,
        issue: error.reason,
        ...(error.status ? { http: error.status } : {}),
        nature,
        secoursConfigure: fallback !== null,
      });
      if (nature !== 'passagère' || !fallback) throw error;
    }
    try {
      const result = await attempt(fallback, audio, mime, doFetch, timeoutMs);
      log({ fournisseur: fallback.name, secours: true, langue_detectee: result.language ?? 'autre', issue: 'transcrit' });
      return result;
    } catch (error) {
      if (error instanceof TranscriptionFailed) {
        log({
          fournisseur: fallback.name,
          secours: true,
          issue: error.reason,
          ...(error.status ? { http: error.status } : {}),
          nature: natureOf(error),
        });
      }
      throw error;
    }
  };
}

async function attempt(
  provider: Configured,
  audio: Uint8Array,
  mime: string,
  doFetch: typeof fetch,
  timeoutMs: number,
): Promise<Transcription> {
  const type = baseMime(mime);
  const form = new FormData();
  form.append('file', new Blob([audio], { type }), `vocal.${EXTENSIONS[type] ?? 'ogg'}`);
  form.append('model', provider.model);
  // `verbose_json` rend aussi la langue détectée.
  form.append('response_format', 'verbose_json');

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  let text: string;
  let language: Locale | null;
  try {
    const response = await doFetch(`${provider.baseUrl}/audio/transcriptions`, {
      method: 'POST',
      headers: { authorization: `Bearer ${provider.key}` },
      body: form,
      signal: controller.signal,
    });
    if (!response.ok) {
      // Le corps d'erreur peut citer la requête : on ne le lit pas.
      await response.body?.cancel();
      throw new TranscriptionFailed('http', response.status);
    }
    const body = (await response.json()) as { text?: unknown; language?: unknown };
    text = String(body.text ?? '').trim();
    language = whisperLanguage(body.language);
  } catch (error) {
    if (error instanceof TranscriptionFailed) throw error;
    throw new TranscriptionFailed(controller.signal.aborted ? 'timeout' : 'network');
  } finally {
    clearTimeout(timer);
  }
  if (!text) throw new TranscriptionFailed('empty');
  return { text, language };
}
