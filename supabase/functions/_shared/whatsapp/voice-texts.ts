// Les phrases de la saisie libre et vocale (ADR-056), dans la langue de
// l'échange : celle du message, pas forcément celle du profil.

import type { Category } from './conversation.ts';
import type { Locale } from './texts.ts';

const plural = (count: number, one: string, many: string) => (count > 1 ? many : one);

function textsFor(n: (x: number) => string) {
  return {
    heard: (source: 'voice' | 'text', transcript: string) =>
      source === 'voice' ? `J’ai entendu : « ${transcript} »` : `J’ai lu : « ${transcript} »`,
    willRecord: (farm: string, day: string) => `Je vais enregistrer pour ${farm}, le ${day} :`,
    lineEggs: (eggs: number) => `Œufs : ${n(eggs)}`,
    lineEggsAsTrays: (eggs: number, trays: number, units: number) =>
      units === 0
        ? `Œufs : ${n(eggs)} (${n(trays)} ${plural(trays, 'alvéole', 'alvéoles')})`
        : `Œufs : ${n(eggs)} (${n(trays)} ${plural(trays, 'alvéole', 'alvéoles')} et ${n(units)} à l’unité)`,
    lineBroken: (broken: number) => `Cassés : ${n(broken)}`,
    lineTrays: (trays: number) => `Alvéoles : ${n(trays)} (= ${n(trays * 30)} œufs)`,
    lineTotal: (total: number) => `Total : ${n(total)} œufs`,
    lineDeaths: (count: number, category: Category) =>
      `Mortalité : ${n(count)} ${category === 'chick' ? plural(count, 'poussin', 'poussins') : plural(count, 'pondeuse', 'pondeuses')}`,
    askConfirm: (source: 'voice' | 'text'): string =>
      source === 'voice'
        ? 'Répondez OUI pour enregistrer, NON pour annuler, ou renvoyez un vocal corrigé.'
        : 'Répondez OUI pour enregistrer, NON pour annuler, ou renvoyez la saisie corrigée.',
    nothingToRecord: 'Rien ne peut être enregistré tel quel. Renvoyez la saisie corrigée.',

    existing: (eggs: number) =>
      `Une collecte existe déjà : ${n(eggs)} œufs ; elle ne sera pas remplacée, corrigez-la dans l’application.`,
    brokenOverEggs: (broken: number, eggs: number) =>
      `Il y a plus de cassés (${n(broken)}) que d’œufs ramassés (${n(eggs)}) : la collecte ne peut pas s’enregistrer ainsi.`,
    brokenOnly: 'Des cassés seuls ne font pas une collecte : dites aussi combien d’œufs ont été ramassés.',
    tooManyDeaths: (present: number, category: Category) =>
      `La ferme ne compte que ${n(present)} ${category === 'chick' ? 'poussins' : 'pondeuses'} : la mortalité ne peut pas s’enregistrer ainsi.`,
    aboveAverage: (total: number, average: number) =>
      `Attention : ${n(total)} œufs, c’est plus du double de la moyenne des 7 derniers jours (${n(average)}). Vérifiez avant de répondre OUI.`,
    unitsOverTray: (units: number, total: number) =>
      `Attention : ${n(units)} œufs à l’unité en plus des alvéoles, soit ${n(total)} œufs en tout. Si ${n(units)} était le total, renvoyez la saisie sans les alvéoles.`,
    feedNotByVoice: 'L’aliment ne se saisit pas de cette façon : écrivez « bonjour » pour passer par le menu.',
    farmUnknownSingle: (name: string) => `Je ne trouve pas la ferme « ${name} » : j’ai pris votre ferme.`,

    saved: 'Saisie enregistrée ✅',
    savedCollection: (trays: number, units: number, total: number, broken: number) =>
      `Collecte : ${n(trays)} ${plural(trays, 'alvéole', 'alvéoles')} et ${n(units)} à l’unité, soit ${n(total)} œufs, dont ${n(broken)} ${plural(broken, 'cassé', 'cassés')}`,

    notUnderstood: (transcript: string) =>
      `Je n’ai pas compris de chiffres dans votre message. J’ai entendu : « ${transcript} ». Réessayez, par exemple : 240 œufs, 5 cassés.`,
    chooseFarm: (unknown?: string) =>
      unknown ? `Je ne trouve pas la ferme « ${unknown} ». Pour quelle ferme ?` : 'Pour quelle ferme ?',
    futureDate: 'Je ne peux pas enregistrer une date future. Renvoyez la saisie avec la bonne date.',
    invalidDate: 'Cette date n’existe pas. Renvoyez la saisie avec la bonne date.',
    expired: 'Cette saisie a expiré, renvoyez-la.',
    tooLong: 'Votre message est trop long, envoyez un vocal de moins d’une minute.',
    transcriptionFailed: 'Je n’ai pas réussi à écouter votre message. Réessayez ou envoyez la saisie par écrit.',
    quotaReached:
      'Vous avez envoyé 20 vocaux en 24 heures. Envoyez la saisie par écrit, ou réessayez plus tard.',
    voiceOff:
      'La saisie par message vocal n’est pas disponible pour l’instant. Écrivez la saisie, par exemple : 240 œufs, 5 cassés.',
    unsupportedAudio: 'Je n’arrive pas à lire ce fichier audio. Envoyez un message vocal enregistré dans WhatsApp.',
    dateLabel: { 'aujourd’hui': 'aujourd’hui', hier: 'hier', 'avant-hier': 'avant-hier' },
  };
}

export type VoiceTexts = ReturnType<typeof textsFor>;

const nfFr = new Intl.NumberFormat('fr-FR');
const nfEn = new Intl.NumberFormat('en');

/** Les nombres à la façon de la langue : « 1 200 » ou « 1,200 ». */
export function numberIn(locale: Locale): (x: number) => string {
  const nf = locale === 'en' ? nfEn : nfFr;
  return (x: number) => nf.format(x);
}

const fr = textsFor(numberIn('fr'));

function englishFor(n: (x: number) => string): VoiceTexts {
  return {
    heard: (source, transcript) => source === 'voice' ? `I heard: “${transcript}”` : `I read: “${transcript}”`,
    willRecord: (farm, day) => `I will record for ${farm}, on ${day}:`,
    lineEggs: (eggs) => `Eggs: ${n(eggs)}`,
    lineEggsAsTrays: (eggs, trays, units) =>
      units === 0
        ? `Eggs: ${n(eggs)} (${n(trays)} ${plural(trays, 'tray', 'trays')})`
        : `Eggs: ${n(eggs)} (${n(trays)} ${plural(trays, 'tray', 'trays')} and ${n(units)} loose)`,
    lineBroken: (broken) => `Broken: ${n(broken)}`,
    lineTrays: (trays) => `Trays: ${n(trays)} (= ${n(trays * 30)} eggs)`,
    lineTotal: (total) => `Total: ${n(total)} eggs`,
    lineDeaths: (count, category) =>
      `Deaths: ${n(count)} ${category === 'chick' ? plural(count, 'chick', 'chicks') : plural(count, 'layer', 'layers')}`,
    askConfirm: (source) =>
      source === 'voice'
        ? 'Reply YES to record, NO to cancel, or send a corrected voice message.'
        : 'Reply YES to record, NO to cancel, or send the corrected entry.',
    nothingToRecord: 'Nothing can be recorded as it is. Send the corrected entry.',

    existing: (eggs) =>
      `A collection already exists: ${n(eggs)} eggs. It will not be replaced; correct it in the app.`,
    brokenOverEggs: (broken, eggs) =>
      `There are more broken eggs (${n(broken)}) than eggs collected (${n(eggs)}): the collection cannot be recorded like this.`,
    brokenOnly: 'Broken eggs alone are not a collection: also say how many eggs were collected.',
    tooManyDeaths: (present, category) =>
      `The farm only has ${n(present)} ${category === 'chick' ? 'chicks' : 'layers'}: the deaths cannot be recorded like this.`,
    aboveAverage: (total, average) =>
      `Warning: ${n(total)} eggs is more than twice the average of the last 7 days (${n(average)}). Check before replying YES.`,
    unitsOverTray: (units, total) =>
      `Warning: ${n(units)} loose eggs on top of the trays, ${n(total)} eggs in all. If ${n(units)} was the total, send the entry again without the trays.`,
    feedNotByVoice: 'Feed is not recorded this way: write “hello” to use the menu.',
    farmUnknownSingle: (name) => `I can’t find the farm “${name}”: I used your farm.`,

    saved: 'Entry recorded ✅',
    savedCollection: (trays, units, total, broken) =>
      `Collection: ${n(trays)} ${plural(trays, 'tray', 'trays')} and ${n(units)} loose, ${n(total)} eggs, including ${n(broken)} broken`,

    notUnderstood: (transcript) =>
      `I didn’t understand any figures in your message. I heard: “${transcript}”. Try again, for example: 240 eggs, 5 broken.`,
    chooseFarm: (unknown) => unknown ? `I can’t find the farm “${unknown}”. Which farm?` : 'Which farm?',
    futureDate: 'I can’t record a future date. Send the entry again with the right date.',
    invalidDate: 'This date doesn’t exist. Send the entry again with the right date.',
    expired: 'This entry has expired, please send it again.',
    tooLong: 'Your message is too long, send a voice message of less than one minute.',
    transcriptionFailed: 'I couldn’t listen to your message. Try again or send the entry in writing.',
    quotaReached: 'You have sent 20 voice messages in 24 hours. Send the entry in writing, or try again later.',
    voiceOff: 'Voice entry is not available for now. Write the entry, for example: 240 eggs, 5 broken.',
    unsupportedAudio: 'I can’t read this audio file. Send a voice message recorded in WhatsApp.',
    dateLabel: { 'aujourd’hui': 'today', hier: 'yesterday', 'avant-hier': 'the day before yesterday' },
  };
}

const en = englishFor(numberIn('en'));

export function voiceTexts(locale: Locale): VoiceTexts {
  return locale === 'en' ? en : fr;
}
