# ADR-061 : Payer pendant l'essai ne fait rien perdre : l'abonnement commence à la fin de l'essai

**Statut** : acceptée
**Date** : 2026-12-13
**Amende** : [ADR-054](ADR-054-paddle-marchand-de-reference.md), note du 12 décembre 2026 (« Premier paiement : l'abonnement commence le jour du paiement »)
**Liée à** : [ADR-018](ADR-018-reglement-d-abonnement.md), [ADR-019](ADR-019-fournisseurs-de-paiement-interchangeables.md), [ADR-023](ADR-023-inscription-en-libre-service.md), [ADR-058](ADR-058-abonnement-mensuel-seulement.md)

## Contexte

L'ADR-054 avait retenu l'« option A » : un client en essai qui paie voit
son abonnement commencer le jour du paiement. Essai jusqu'au 26 décembre,
paiement le 12 : période payée du 12 décembre au 12 janvier, et douze jours
d'essai offerts perdus. Payer tôt punit le client qui fait confiance.

Décision du produit, le 13 décembre 2026 : **payer tôt ne fait pas
perdre ; l'abonnement commence à la fin de l'essai.**

## Décision

* **Pendant l'essai**, un paiement est encaissé tout de suite. L'essai
  court jusqu'à son terme, et la première période payée commence à sa fin :
  essai jusqu'au 26 décembre, payé du 26 décembre au 26 janvier.
* **Après l'essai** (échu), rien ne change : la période commence au paiement.
* Aucune valeur nouvelle dans l'énumération des statuts. Le client est
  `active` dès l'encaissement, avec une `current_period_start` **future** :
  c'est ce qui dit « payé, pas encore commencé ». `current_period_end` est la
  fin réelle de la période payée (fin d'essai + un mois). `has_active_access`
  et `organization_write_locked` ne changent pas : un `active` dans sa
  période a l'accès complet, sans verrou.
* L'écran dit : « Essai jusqu'au 26/12/2026, puis abonnement payé jusqu'au
  26/01/2027 ». Le serveur dit la date ; l'application ne la calcule pas.

### Le mécanisme Paddle : encaisser maintenant, puis décaler l'échéance

Trois mécanismes ont été pesés.

**(a) Encaisser tout de suite, puis décaler l'échéance de l'abonnement
Paddle** (`PATCH /subscriptions/{id}` avec `next_billed_at` = fin d'essai +
un mois, `proration_billing_mode: do_not_bill`). **Retenu.**

**(b) Un essai porté par Paddle** (période d'essai sur le prix, ou prix
hors catalogue avec essai de N jours, prélèvement à la fin). **Écarté** :
rien n'est encaissé le jour où le client paie (« payer tôt » devient
« enregistrer une carte »), l'abonnement Paddle naît `trialing` pour 0 €
(le cas qui a déjà produit un encaissement non réglé, note du 12 décembre
de l'ADR-054), la durée d'essai restante varie par client donc il faudrait
un prix hors catalogue par paiement (le contrôle prix Paddle contre
`plan_prices` et `planFromPriceId` ne s'y appliquent plus), et l'essai
cesserait d'appartenir à Wousson seul (ADR-023).

**(c) Une transaction à date de facturation décalée**, posée à la
création. Écarté : ce que la création d'une transaction accepte comme période
de facturation n'est pas assez documenté pour y appuyer la facturation d'un
abonné, et la date voulue peut changer entre l'ouverture de la page et le
paiement.

**Pourquoi (a).** L'encaissement, la facture, la TVA et le remboursement
restent ceux d'une vente ordinaire : montant plein, prix du catalogue,
premier paiement reconnu comme aujourd'hui. Le seul geste nouveau est un
réglage de date, qui ne touche ni au montant ni à la carte.

### Qui décide de la date : la base

Le client n'envoie ni montant ni date. Le webhook non plus ne la calcule
pas : **la base la fixe**. `settle_subscription_payment` voit un abonnement
`trialing` dont l'essai court encore, ignore la fin de période que Paddle
facture (le jour du paiement + un mois) et enregistre `current_period_start`
= fin d'essai, `current_period_end` = fin d'essai + un mois. Une transaction
rejouée tard ne raccourcit jamais une période déjà payée (règle conservée).

### Aligner Paddle sur la base

Une fois le règlement écrit, le cœur du webhook relit la période en base. Si
la période payée n'a pas commencé (début futur), il demande à l'adaptateur
d'**aligner l'échéance du fournisseur** : `alignBilling(abonnement, finDePériode)`,
verbe neutre, optionnel dans le contrat `PaymentProvider` (ADR-019). Le cœur
ne nomme toujours aucun fournisseur.

* L'adaptateur relit l'abonnement Paddle. Il ne fait que **retarder**,
  jamais avancer : si la base n'est pas plus tardive que `next_billed_at`, il ne fait rien. Un `active` seulement ;
  `trialing`, `paused` ou `canceled` côté Paddle : rien.
* **Idempotent** : rejouer règle une échéance déjà alignée = aucun appel.
  Deux webhooks, ou deux appareils qui paient ensemble, aboutissent au même
  état ; `start_subscription_checkout` refuse déjà un second paiement.
* **La fenêtre où le règlement est écrit mais où le PATCH échoue** : le
  webhook répond 503, Paddle rejoue. Le rejeu retrouve `already_applied`,
  relit la période en base, et réessaie l'alignement. Le règlement n'est
  jamais perdu, l'accès est déjà correct (c'est la base qui décide), et le
  seul risque est un prélèvement trop tôt si l'échec dure jusqu'à la date de
  Paddle : un rejeu tous les quelques minutes pendant plusieurs jours l'en
  écarte. Un événement `subscription.*` ultérieur rejoue le même contrôle.
* Le PATCH est déclenché **après** le règlement, jamais avant : la base reste
  la source de vérité de l'accès, et un échec Paddle ne retire rien au client.

### Ce que voit le client chez Paddle

Montant plein payé le jour du paiement ; prochain prélèvement à la fin de
l'essai + un mois (26 janvier). **La facture porte la période que Paddle
connaît** (12 décembre au 12 janvier) : la période réelle servie est plus
longue, ce que l'écran Wousson dit. C'est l'écart assumé du mécanisme (a).

### Remboursement

Un remboursement total d'un premier paiement fait pendant l'essai **rend
le client à son essai** (statut `trialing`, échéance = fin d'essai) et non
à une période fermée. Avant, `refund_subscription_payment` aurait ramené la
fin de période à « maintenant » sous une période qui n'a pas commencé, ce que
la contrainte `subscriptions_period_order` refuse. L'annulation de
l'abonnement Paddle reste un geste du responsable de l'équipe, comme pour
tout remboursement.

Un remboursement plus tardif suit la règle générale de l’ADR-054 : il ne
retire que le temps que ce règlement couvrait encore, et ne coupe pas un
client qu’un autre règlement couvre.

### Bac à sable

Le geste se rejoue sans carte réelle : cartes de test Paddle, essai de 14
jours, paiement au jour J+2. À vérifier : `next_billed_at` chez Paddle après
le webhook, l'écran « Essai jusqu'au… puis abonnement payé jusqu'au… », et
l'absence de second prélèvement.

## Conséquences

* Aucune migration de données : aucun client n'a payé en production.
* Une migration réécrit `settle_subscription_payment` et
  `refund_subscription_payment` ; aucune colonne, aucun type.
* Le contrat `PaymentProvider` gagne un verbe optionnel `alignBilling`.
* L'écran Abonnement distingue « payé, pas commencé » (début futur) de
  « actif ». Le tableau de bord de la plateforme compte ces clients actifs :
  ils ont payé.
* La bannière de fin d'essai ne s'affiche plus pour eux : ils ne sont plus
  `trialing`.
