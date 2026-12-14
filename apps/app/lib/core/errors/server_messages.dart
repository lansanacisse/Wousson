/// Les messages que le serveur rédige lui-même, et leur traduction.
///
/// POURQUOI UN CATALOGUE ICI, ET PAS SUR LE SERVEUR (ADR-022). Les
/// fonctions PostgreSQL lèvent leurs refus en français, et ces phrases
/// s'affichent telles quelles : « Dernier responsable actif : nommez-en un
/// autre », « Période close ». Les réécrire dans chaque langue imposerait de
/// redéfinir chaque fonction dans une nouvelle migration. Le client les
/// reconnaît donc à leur texte, et les traduit.
///
/// `%` marque une valeur que le serveur insère ; elle passe telle quelle,
/// dans le même ordre, dans la traduction.
///
/// `server_messages_test.dart` lit les migrations et les Edge Functions, et
/// échoue si un message qu'elles peuvent renvoyer manque ici. Un message
/// nouveau exige donc sa traduction dans la même PR que sa migration.
library;

import '../i18n/l10n.dart';

class ServerMessage {
  const ServerMessage(this.fr, this.en);

  /// Le texte exact que le serveur envoie, `%` compris.
  final String fr;

  final String en;
}

const List<ServerMessage> serverMessages = <ServerMessage>[
  // --- PostgreSQL -------------------------------------------------------
  ServerMessage(
    '% ne règle pas en %. Aucun tarif n’est publié dans une devise qu’il accepte.',
    '% does not accept payments in %. No price is published in a currency it accepts.',
  ),
  ServerMessage(
    'Abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler',
    'Subscription expired: data entry is suspended, your data stays available. The organisation’s supervisor can renew it',
  ),
  ServerMessage('Adresse invalide', 'Invalid address'),
  ServerMessage('Aucun abonnement à résilier', 'No subscription to cancel'),
  ServerMessage('Aucune alerte désignée', 'No alert selected'),
  ServerMessage('Aucune organisation active', 'No active organisation'),
  ServerMessage('Authentification requise', 'Sign-in required'),
  ServerMessage(
    'Ce compte appartient déjà à une autre organisation',
    'This account already belongs to another organisation',
  ),
  ServerMessage(
    'Seul un membre actif relie un numéro WhatsApp',
    'Only an active member links a WhatsApp number',
  ),
  ServerMessage(
    'Ce geste n’appartient pas à votre rôle',
    'This action is not part of your role',
  ),
  ServerMessage(
    'Ce paiement est ouvert chez le fournisseur : il ne peut pas être abandonné ici, reprenez-le ou laissez-le expirer',
    'This payment is open with the provider: it cannot be abandoned here, resume it or let it expire',
  ),
  ServerMessage(
    'Ce règlement n’est plus annulable',
    'This payment can no longer be cancelled',
  ),
  ServerMessage(
    'Ce règlement porterait le total encaissé à % pour une vente de %',
    'This payment would bring the total collected to % for a sale of %',
  ),
  ServerMessage(
    'Cette adresse est déjà membre de l’organisation',
    'This address is already a member of the organisation',
  ),
  ServerMessage(
    'Cette adresse ne peut pas être invitée',
    'This address cannot be invited',
  ),
  ServerMessage(
    'Cette alerte ne concerne pas votre rôle',
    'This alert does not concern your role',
  ),
  ServerMessage(
    'Cette invitation ne concerne pas ce compte',
    'This invitation is not for this account',
  ),
  ServerMessage(
    'Cette organisation doit conserver au moins un responsable actif',
    'This organisation must keep at least one active supervisor',
  ),
  ServerMessage(
    'Cette vente porte % déjà encaissé : contre-passer les règlements avant de la sortir des comptes',
    'This sale already has % collected: reverse the payments before removing it from the accounts',
  ),
  ServerMessage(
    'Cette vente tomberait à % alors que % a déjà été encaissé',
    'This sale would drop to % although % has already been collected',
  ),
  ServerMessage(
    'Cinq justificatifs au plus par dépense : retirez-en un avant d’en joindre un autre',
    'Five receipts at most per expense: remove one before attaching another',
  ),
  ServerMessage(
    'Clôturez d’abord % : un mois antérieur porte des données et reste ouvert',
    'Close % first: an earlier month has data and is still open',
  ),
  ServerMessage(
    'Date future : le % n’a pas encore eu lieu',
    'Future date: % has not happened yet',
  ),
  ServerMessage(
    'Dernier responsable actif : demandez la suppression de l’organisation, ou nommez d’abord un autre responsable',
    'Last active supervisor: request the deletion of the organisation, or appoint another supervisor first',
  ),
  ServerMessage(
    'Dernier responsable actif : nommez-en un autre avant de le retirer',
    'Last active supervisor: appoint another one before removing them',
  ),
  ServerMessage('Droit insuffisant pour inviter', 'Not allowed to invite'),
  ServerMessage(
    'Trop d’invitations en une heure. Réessayez plus tard.',
    'Too many invitations in one hour. Try again later.',
  ),
  ServerMessage('Ferme hors de votre périmètre', 'Farm outside your scope'),
  ServerMessage(
    'Ferme inconnue dans cette organisation',
    'Unknown farm in this organisation',
  ),
  ServerMessage('Ferme introuvable', 'Farm not found'),
  ServerMessage(
    'Impossible de tirer une référence de paiement libre',
    'Could not draw a free payment reference',
  ),
  ServerMessage('Invitation déjà %', 'Invitation already %'),
  ServerMessage('Invitation expirée', 'Invitation expired'),
  ServerMessage('Invitation introuvable', 'Invitation not found'),
  ServerMessage(
    'La demande de suppression ne se pose ni ne se retire à la main',
    'A deletion request cannot be set or removed by hand',
  ),
  ServerMessage(
    'La devise de l’organisation est % : rechargez l’application avant d’enregistrer ce montant',
    'The organisation’s currency is %: reload the app before recording this amount',
  ),
  ServerMessage(
    'La devise ne se change plus : des montants sont déjà enregistrés en %',
    'The currency can no longer change: amounts are already recorded in %',
  ),
  ServerMessage('Arrivage introuvable', 'Arrival not found'),
  ServerMessage('Cet arrivage est annulé', 'This arrival is cancelled'),
  ServerMessage(
    'L’effectif des poussins passerait à % le %',
    'The chick count would fall to % on %',
  ),
  ServerMessage(
    'L’effectif des pondeuses passerait à % le %',
    'The layer count would fall to % on %',
  ),
  ServerMessage(
    'La mise en place ne s’annule pas : corrigez-la',
    'The initial placement cannot be cancelled: correct it instead',
  ),
  ServerMessage(
    'Seul un arrivage se modifie ou s’annule',
    'Only an arrival can be edited or cancelled',
  ),
  ServerMessage(
    'La ferme ne compte que % poussins disponibles à partir du %',
    'The farm only has % chicks available from %',
  ),
  ServerMessage(
    'La ferme ne compte que % pondeuses disponibles à partir du %',
    'The farm only has % layers available from %',
  ),
  ServerMessage(
    'La quantité mise en ponte doit être positive',
    'The quantity moved to laying must be positive',
  ),
  ServerMessage(
    'Le délai d’annulation court encore : suppression possible à partir du %',
    'The cancellation period is still running: deletion possible from %',
  ),
  ServerMessage(
    'Le mois % n’est pas révolu : il se clôture à partir du %',
    'Month % is not over: it can be closed from %',
  ),
  ServerMessage(
    'Le nom de l’organisation est obligatoire',
    'The organisation name is required',
  ),
  ServerMessage(
    'Le nom saisi ne correspond pas à la ferme',
    'The name entered does not match the farm',
  ),
  ServerMessage(
    'Le nom saisi ne correspond pas à l’organisation',
    'The name entered does not match the organisation',
  ),
  ServerMessage(
    'Le numéro de bon est attribué par le serveur',
    'The note number is assigned by the server',
  ),
  ServerMessage(
    'Le numéro de facture est attribué par le serveur',
    'The invoice number is assigned by the server',
  ),
  ServerMessage(
    'Le numéro de reçu est attribué par le serveur',
    'The receipt number is assigned by the server',
  ),
  ServerMessage(
    'Le numéro d’une pièce émise ne se modifie pas',
    'The number of an issued document cannot be changed',
  ),
  ServerMessage(
    'Le responsable de cette organisation n’a pas demandé sa suppression',
    'The supervisor of this organisation has not requested its deletion',
  ),
  ServerMessage(
    'Le rôle agent terrain n’existe plus',
    'The field agent role no longer exists',
  ),
  ServerMessage(
    'L’adresse de ce compte n’est pas confirmée',
    'This account’s address is not confirmed',
  ),
  ServerMessage('Membre introuvable', 'Member not found'),
  ServerMessage(
    'Moyen de paiement indisponible : %',
    'Payment method unavailable: %',
  ),
  ServerMessage(
    'Un abonnement est déjà en cours. Gérez-le depuis « Gérer mon abonnement ».',
    'A subscription is already running. Manage it from “Manage my subscription”.',
  ),
  ServerMessage(
    'Cet abonnement se résilie depuis « Gérer mon abonnement ».',
    'This subscription is cancelled from “Manage my subscription”.',
  ),
  ServerMessage(
    'Aucun abonnement en ligne à gérer.',
    'No online subscription to manage.',
  ),
  ServerMessage(
    'Facture ou fin de période absente',
    'Invoice or period end missing',
  ),
  ServerMessage(
    'Statut d’abonnement inattendu : %',
    'Unexpected subscription status: %',
  ),
  ServerMessage(
    'Le paiement par carte est momentanément indisponible. Réessayez plus tard.',
    'Card payment is temporarily unavailable. Try again later.',
  ),
  ServerMessage(
    'La page de paiement n’a pas pu être ouverte. Réessayez dans un instant.',
    'The payment page could not be opened. Try again in a moment.',
  ),
  ServerMessage('Offre inconnue : %', 'Unknown plan: %'),
  ServerMessage(
    'Wousson ne propose que l’abonnement mensuel.',
    'Wousson only offers the monthly subscription.',
  ),
  ServerMessage('Organisation inconnue', 'Unknown organisation'),
  ServerMessage('Organisation introuvable', 'Organisation not found'),
  ServerMessage('Plan inconnu : %', 'Unknown plan: %'),
  ServerMessage(
    'Période close : % est clôturé pour cette ferme, plus aucune saisie ni correction n\'y entre',
    'Period closed: % is closed for this farm, no more entries or corrections can go into it',
  ),
  ServerMessage('Référence inconnue', 'Unknown reference'),
  ServerMessage(
    'Référence inconnue ou déjà réglée',
    'Unknown or already paid reference',
  ),
  ServerMessage(
    'Réservé au responsable de cette ferme',
    'Reserved for this farm’s supervisor',
  ),
  ServerMessage(
    'Réservé au responsable de l’organisation',
    'Reserved for the organisation’s supervisor',
  ),
  ServerMessage('Réservé à l’équipe Wousson', 'Reserved for the Wousson team'),
  ServerMessage('Conversation introuvable', 'Conversation not found'),
  ServerMessage(
    'Trop de demandes pour cette adresse. Patientez quelques minutes, puis réessayez.',
    'Too many requests for this address. Wait a few minutes, then try again.',
  ),
  ServerMessage(
    'Ce lien a expiré ou a déjà servi. Connectez-vous : si votre adresse est déjà confirmée, vous entrerez. Sinon, inscrivez-vous de nouveau avec la même adresse, un nouveau lien partira.',
    'This link has expired or has already been used. Sign in: if your address is already confirmed, you will get in. Otherwise, sign up again with the same address and a new link will be sent.',
  ),
  ServerMessage(
    'Ce mot de passe est refusé. Choisissez-en un autre.',
    'This password is refused. Choose another one.',
  ),
  ServerMessage(
    'Le service d’inscription n’est pas configuré.',
    'The sign-up service is not configured.',
  ),
  ServerMessage(
    'Les conditions d’utilisation ont changé. Rechargez la page pour lire la nouvelle version.',
    'The terms of use have changed. Reload the page to read the new version.',
  ),
  ServerMessage(
    'L’inscription n’a pas pu aboutir. Réessayez.',
    'The sign-up could not be completed. Try again.',
  ),
  ServerMessage('Requête invalide.', 'Invalid request.'),
  ServerMessage(
    'Trop de demandes en peu de temps. Réessayez dans une heure.',
    'Too many requests in a short time. Try again in an hour.',
  ),
  ServerMessage(
    'Acceptez d’abord les conditions d’utilisation',
    'First accept the terms of use',
  ),
  ServerMessage(
    'Ce compte appartient déjà à une organisation',
    'This account already belongs to an organisation',
  ),
  ServerMessage(
    'Identifiant d’opération manquant',
    'Missing operation identifier',
  ),
  ServerMessage(
    'Le nom de la ferme est obligatoire',
    'The farm name is required',
  ),
  ServerMessage(
    'Un compte de l’équipe Wousson ne crée pas d’organisation cliente',
    'A Wousson team account does not create a customer organisation',
  ),
  ServerMessage(
    'Ferme de destination inconnue dans votre organisation',
    'Destination farm unknown in your organisation',
  ),
  ServerMessage(
    'Ferme d’origine hors de votre périmètre',
    'Origin farm outside your scope',
  ),
  ServerMessage(
    'La ferme d’origine ne compte que % bêtes de cette catégorie',
    'The origin farm only has % birds in this category',
  ),
  ServerMessage(
    'La quantité transférée doit être positive',
    'The transferred quantity must be positive',
  ),
  ServerMessage(
    'Une ferme ne se transfère pas à elle-même',
    'A farm cannot transfer to itself',
  ),
  ServerMessage(
    'Seul un responsable attribue les blocs de gestes',
    'Only a supervisor assigns task groups',
  ),
  ServerMessage('Précisez les blocs de gestes', 'Specify the task groups'),
  ServerMessage(
    'Ce compte n’est pas membre de votre organisation',
    'This account is not a member of your organisation',
  ),
  ServerMessage(
    'Réservé à l’équipe plateforme',
    'Reserved for the platform team',
  ),
  ServerMessage(
    'Disposition de l’accueil invalide',
    'Invalid home page layout',
  ),
  ServerMessage('Statut d’échec inattendu : %', 'Unexpected failure status: %'),
  ServerMessage(
    'Stock insuffisant : % disponible, % demandé',
    'Insufficient stock: % available, % requested',
  ),
  ServerMessage(
    'Un compte de l’équipe ne se ferme pas depuis l’application',
    'A team account cannot be closed from the app',
  ),
  ServerMessage(
    'Un compte de l’équipe Wousson n’appartient à aucune organisation',
    'A Wousson team account does not belong to any organisation',
  ),
  ServerMessage(
    'Un gestionnaire doit être rattaché à une ferme',
    'A farm manager must be attached to a farm',
  ),
  ServerMessage(
    'Un responsable couvre toute l’organisation, pas une ferme',
    'A supervisor covers the whole organisation, not one farm',
  ),
  ServerMessage(
    'Vous ne pouvez pas modifier votre propre rôle',
    'You cannot change your own role',
  ),
  ServerMessage(
    'Vous ne pouvez pas retirer votre propre accès',
    'You cannot remove your own access',
  ),
  ServerMessage(
    'Vous ne pouvez pas vous retirer vous-même',
    'You cannot remove yourself',
  ),

  // --- Edge Functions ---------------------------------------------------
  ServerMessage(
    'Adresse et mot de passe actuel sont obligatoires.',
    'Address and current password are required.',
  ),
  ServerMessage(
    'Adresse et role sont obligatoires.',
    'Address and role are required.',
  ),
  ServerMessage('Adresse invalide.', 'Invalid address.'),
  ServerMessage('Authentification requise.', 'Sign-in required.'),
  ServerMessage(
    'Ce lien a expire ou a deja servi. Demandez-en un nouveau.',
    'This link has expired or has already been used. Request a new one.',
  ),
  ServerMessage(
    'Ce lien a expire ou a deja servi. Refaites la demande.',
    'This link has expired or has already been used. Make the request again.',
  ),
  ServerMessage(
    'Cette adresse est deja membre de votre organisation.',
    'This address is already a member of your organisation.',
  ),
  ServerMessage(
    'Cette adresse est deja utilisee par un autre compte.',
    'This address is already used by another account.',
  ),
  ServerMessage(
    'Indiquez un moyen de paiement et une offre.',
    'Choose a payment method and a plan.',
  ),
  ServerMessage('Jeton absent.', 'Missing token.'),
  ServerMessage(
    'Le mot de passe actuel ne correspond pas.',
    'The current password does not match.',
  ),
  ServerMessage(
    'Le paiement n a pas pu etre prepare.',
    'The payment could not be prepared.',
  ),
  ServerMessage(
    'Le service de reinitialisation n est pas configure.',
    'The reset service is not configured.',
  ),
  ServerMessage(
    'Le service de reinitialisation n est pas configure. Variables absentes : %.',
    'The reset service is not configured. Missing variables: %.',
  ),
  ServerMessage('Methode non supportee.', 'Method not supported.'),
  ServerMessage('Requete invalide.', 'Invalid request.'),
  ServerMessage(
    'Session expiree. Reconnectez-vous.',
    'Session expired. Sign in again.',
  ),
  ServerMessage('Session requise.', 'Session required.'),
  ServerMessage('Règlement inconnu.', 'Unknown payment.'),
  ServerMessage('Règlement introuvable.', 'Payment not found.'),
  ServerMessage(
    'Ce règlement n’a pas de facture.',
    'This payment has no invoice.',
  ),
  ServerMessage(
    'La facture n’a pas pu être lue.',
    'The invoice could not be read.',
  ),
  ServerMessage(
    'La facture n’a pas pu être ouverte. Réessayez dans un instant.',
    'The invoice could not be opened. Try again in a moment.',
  ),
  ServerMessage(
    'Trop de demandes en peu de temps. Reessayez dans une heure.',
    'Too many requests in a short time. Try again in an hour.',
  ),
  ServerMessage(
    'Trop de tentatives en peu de temps. Reessayez dans un moment.',
    'Too many attempts in a short time. Try again in a moment.',
  ),

  // --- Achats d'aliment et mouvements de stock (ADR-036) -----------------
  ServerMessage(
    'Ce mouvement est annulé : il ne se corrige plus',
    'This movement is cancelled: it can no longer be corrected',
  ),
  ServerMessage(
    'Ce mouvement est déjà annulé',
    'This movement is already cancelled',
  ),
  ServerMessage(
    'Ce mouvement vient d’une dépense : le corriger ou l’annuler depuis Dépenses',
    'This movement comes from an expense: correct or cancel it from Expenses',
  ),
  ServerMessage(
    'Cet article a déjà un stock : enregistrer une correction en hausse',
    'This item already has stock: record an upward correction',
  ),
  ServerMessage(
    'Cette dépense a fait entrer de l’aliment en stock : la corriger ou l’annuler depuis sa feuille',
    'This expense brought feed into stock: correct or cancel it from its form',
  ),
  ServerMessage(
    'Cette dépense est déjà annulée',
    'This expense is already cancelled',
  ),
  ServerMessage(
    'Cette dépense n’a pas fait entrer d’aliment en stock',
    'This expense did not bring any feed into stock',
  ),
  ServerMessage(
    'Choisir un article d’aliment de cette ferme',
    'Choose a feed item from this farm',
  ),
  ServerMessage(
    'Conversion impossible : % ne se convertit pas en %',
    'Conversion impossible: % cannot be converted into %',
  ),
  ServerMessage(
    'Corriger le mouvement d’origine, pas sa correction',
    'Correct the original movement, not its correction',
  ),
  ServerMessage('Dépense introuvable', 'Expense not found'),
  ServerMessage(
    'La quantité achetée doit être positive',
    'The purchased quantity must be positive',
  ),
  ServerMessage(
    'La quantité corrigée doit être positive : pour l’effacer, annuler le mouvement',
    'The corrected quantity must be positive: to remove it, cancel the movement',
  ),
  ServerMessage('Mouvement introuvable', 'Movement not found'),
  // --- Annuler une vente (ADR-059) ----------------------------------------
  ServerMessage('Vente introuvable', 'Sale not found'),
  ServerMessage(
    'Cette vente est contre-passée : elle ne s’annule plus',
    'This sale has been reversed: it can no longer be cancelled',
  ),
  ServerMessage(
    'Un achat d’aliment s’enregistre dans Dépenses',
    'A feed purchase is recorded in Expenses',
  ),
  ServerMessage(
    'Un achat d’aliment s’enregistre par la feuille Dépense',
    'A feed purchase is recorded through the expense form',
  ),
  ServerMessage(
    'Un article porte déjà ce nom dans cette ferme',
    'An item already has this name on this farm',
  ),
  ServerMessage(
    'Une correction ou une annulation passe par la fiche du mouvement',
    'A correction or cancellation goes through the movement details',
  ),
  ServerMessage(
    'Une dépense annulée ne se corrige plus',
    'A cancelled expense can no longer be corrected',
  ),
  ServerMessage(
    'Une dépense existante ne devient pas un achat d’aliment',
    'An existing expense does not become a feed purchase',
  ),
  ServerMessage(
    'Une dépense porte un montant strictement positif',
    'An expense carries a strictly positive amount',
  ),
  ServerMessage('Une justification est obligatoire', 'A reason is required'),

  // --- Retours de l'essai du 18 novembre 2026 ---------------------------
  ServerMessage('Votre nom est obligatoire', 'Your name is required'),
  ServerMessage(
    'Stock d’œufs insuffisant : % œufs disponibles le %, la vente en demande %',
    'Not enough eggs: % eggs available on %, the sale requires %',
  ),
  ServerMessage('Ferme inaccessible', 'Farm not accessible'),
  ServerMessage(
    'Seul le responsable ouvre une ferme',
    'Only the farm owner can open a farm',
  ),
  ServerMessage(
    'Une ferme porte déjà ce nom dans votre organisation',
    'A farm already has this name in your organisation',
  ),
  ServerMessage(
    'Seul le responsable tient la fiche de l’entreprise',
    'Only the farm owner can edit the company details',
  ),
  ServerMessage(
    'Une mention dépasse la longueur permise',
    'One of the details is too long',
  ),
  ServerMessage(
    'Ce numéro de téléphone n’est pas valide',
    'This phone number is not valid',
  ),
  ServerMessage(
    'Cette adresse électronique n’est pas valide',
    'This email address is not valid',
  ),

  // --- Notifications, rédigées par `app.refresh_notifications` -----------
  ServerMessage('Stock bas : %', 'Low stock: %'),
  ServerMessage(
    'Il reste % % sur un seuil de % % à %.',
    '% % left, against a threshold of % % at %.',
  ),
  ServerMessage('Créance en retard : %', 'Overdue receivable: %'),
  ServerMessage(
    '% % restent dus depuis la vente du %.',
    '% % still owed since the sale of %.',
  ),
  ServerMessage('Collecte non saisie à %', 'Collection not entered at %'),
  ServerMessage(
    'Aucune collecte n’a été enregistrée pour la journée du %.',
    'No collection has been recorded for %.',
  ),
  // Le carnet des partenaires (ADR-049).
  ServerMessage(
    'Une vente à crédit nomme son client : choisissez ou créez sa fiche',
    'A credit sale names its customer: choose or create their contact',
  ),
  ServerMessage(
    'Cette fiche n’appartient pas à votre organisation',
    'This contact does not belong to your organisation',
  ),
  ServerMessage(
    'Seul le responsable archive une fiche',
    'Only the supervisor archives a contact',
  ),
  ServerMessage(
    'Seul le responsable fusionne deux fiches de son organisation',
    'Only the supervisor merges two contacts of their organisation',
  ),
  ServerMessage(
    'Ajoutez un numéro à la fiche pour relancer ce client',
    'Add a number to the contact card to remind this customer',
  ),
  ServerMessage(
    'Ce client ne doit rien dans vos fermes',
    'This customer owes nothing on your farms',
  ),
  ServerMessage(
    'Les ventes de ce client sont dans plusieurs devises',
    'This customer’s sales are in several currencies',
  ),
  ServerMessage(
    'Une fiche ne se fusionne pas avec elle-même',
    'A contact cannot be merged with itself',
  ),
  ServerMessage(
    'Un règlement n’est jamais négatif',
    'A payment is never negative',
  ),
  ServerMessage(
    'Cette vente est annulée : elle ne reçoit plus de règlement',
    'This sale is cancelled: it no longer takes payments',
  ),
  ServerMessage(
    'Cette vente est contre-passée : elle ne reçoit plus de règlement',
    'This sale is reversed: it no longer takes payments',
  ),
  ServerMessage(
    'Seule une vente annulée se rétablit',
    'Only a cancelled sale can be restored',
  ),
  ServerMessage(
    'Seule une dépense annulée se rétablit',
    'Only a cancelled expense can be restored',
  ),
  ServerMessage(
    'Un achat d’aliment annulé ne se rétablit pas : enregistrez un nouvel achat',
    'A cancelled feed purchase cannot be restored: record a new purchase',
  ),
];

/// Le motif d'un message : `%` devient une capture, le reste se compare au
/// caractère près, sauf la casse de l'initiale : les refus ont pris une
/// majuscule le 12 décembre 2026, et une base encore à l'ancienne écriture
/// doit être reconnue tant que la migration n'est pas en ligne.
final List<(RegExp, ServerMessage)> _patterns = <(RegExp, ServerMessage)>[
  for (final entry in serverMessages)
    (RegExp(_pattern(entry.fr), dotAll: true), entry),
];

String _pattern(String fr) {
  final body = fr.split('%').map(RegExp.escape).join('(.+?)');
  if (fr.isEmpty) return '^\$';
  final lower = fr[0].toLowerCase();
  final upper = fr[0].toUpperCase();
  if (lower == upper) return '^$body\$';
  return '^[$lower$upper]${body.substring(1)}\$';
}

/// Le message du serveur dans la langue de l'interface.
///
/// En français, il passe tel quel. Dans une autre langue, il est reconnu et
/// traduit, ses valeurs reportées dans le même ordre. UN MESSAGE INCONNU NE
/// PASSE JAMAIS EN FRANÇAIS à un lecteur anglophone : il devient une phrase
/// générique, et le texte d'origine reste dans le détail technique.
String translateServerMessage(String message, AppLocalizations l) {
  if (l.localeName.startsWith('fr')) return message;

  for (final (pattern, entry) in _patterns) {
    final match = pattern.firstMatch(message.trim());
    if (match == null) continue;
    var i = 0;
    return entry.en.replaceAllMapped('%', (_) => match.group(++i) ?? '');
  }
  return l.errorServerGeneric;
}
