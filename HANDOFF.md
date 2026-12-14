# Reprise : après la recette du 14 décembre

État au 14 décembre 2026, soir. La branche `suite-recette-14-12` est
**fusionnée dans `main`** (PR #102, puis #103). Ce qui suit reste vrai pour
la production : **aucune migration 20261214* n’y est appliquée** à notre
connaissance, et `billing-portal` n’est pas déployée. À vérifier par
`supabase migration list` avant tout geste.

## Ce qui est fait (14 commits de recette)

| Commit | Changement |
| --- | --- |
| `d7e90a3` | Une sortie annulée ne compte plus dans « Sorties sur 7 jours » |
| `0b56d0e` | La ration d’un aliment se règle depuis sa fiche |
| `f5a56af` | Un article de stock s’archive et se rétablit |
| `27133dd` | L’historique de l’abonnement ouvre la facture de chaque règlement (fonction `billing-portal`, **à déployer**) |
| `55fd4d1` | Une vente annulée ne propose plus « Corriger » |
| `f6d55d8` | Un règlement supérieur au dû se dit avant l’envoi |
| `e51b56c` | La mise en ponte ne propose plus toute la bande |
| `eaa1db0` | Une collecte saisie au mauvais jour change de date |
| `152ae91` | « Enregistrer » ne sort plus de l’écran pendant une collecte (la cause des 3 clics) |
| `e7b50e9` | Le coût par alvéole dit « Non calculé » sans coût saisi |
| `6b1d601` | Marges : l’avertissement conseille l’achat, pas le stock initial |
| `e21130b` | Un œuf cassé se dit « cassé » partout |
| `99e1266` | « Aucune entrée » se lit en entier sur petit écran |
| `72fdda2` | Le prix du site anglais s’écrit « €22 » |

Vérifié aussi : rétablir une vente comptant sans client exige une fiche
client. C’est voulu (ADR-049, ADR-059).

## Décisions prises

* **Migrations A à E : autorisées en transaction annulée seulement.** Les
  écrire et les tester, ne rien appliquer sans un nouvel accord.
* **B : fusionner** la branche `suppression-sans-blocage` avec les messages
  de la migration `20261212195000`.
* **#58 à #62 : la lecture se ferme**, sauf aux blocs Ventes ou Dépenses
  concernés, avec un nouvel ADR (ADR-064, **à écrire**).
* Les événements Paddle `adjustment.*` restent désactivés tant que A n’est
  pas en production.
* Ni fusion, ni `supabase db push`, ni déploiement de `billing-portal` sans
  redemander.

## Migrations en attente

**Elles sont dans cette branche, avec l’application adaptée et leurs tests.
Aucune n’est appliquée.**

| | Fichier | Objet | Tickets |
| --- | --- | --- | --- |
| A | `20261214090000_un_ancien_remboursement_ne_coupe_pas_l_acces.sql` | Rembourser un ancien règlement ne coupe plus un client à jour | |
| B | `20261214100000_la_suppression_ne_bloque_plus.sql` | Une organisation échue se supprime ; un compte retenu ailleurs est gardé | |
| C | `20261214130000_l_abonnement_se_lit_par_le_responsable.sql` | L’abonnement se lit par le responsable et l’équipe ; les autres savent seulement si la saisie est ouverte (`entry_locked`) | #63 |
| D | `20261214110000_on_entre_par_invitation.sql` | On entre dans une organisation par invitation | #57, #66, #71 |
| E | `20261214120000_les_indicateurs_se_ferment_aux_visiteurs.sql` | Les fonctions d’indicateurs demandent un compte | #65, #67, #72 à #76 |
| + | `20261214140000_la_lecture_de_l_argent_suit_les_blocs.sql` | La lecture de l’argent suit les blocs | #58 à #62 |

**État :** les six jouées ensemble sur une base Supabase **locale**, dans une
transaction annulée : 1992 vérifications réussies, 0 échec. Jamais jouées
contre la production. Avec l’application adaptée : `flutter analyze` sans
problème, 1088 tests Flutter réussis, 1 ignoré.

Elles vont avec la version de l’application qui scinde `finance.read` en
`sales.read` et `expenses.read` : les livrer ensemble.

## Reste à faire

Faits depuis (commits `528216d`, `3b902ee`, `2575c7d`) : ADR-064 et sa ligne
dans `CLAUDE.md`, ADR-027 marquée amendée, ADR-039, ADR-054 et ADR-061 mis à
jour, `docs/roles-access.md`, nombre de migrations (120), et `known.json`
réduit aux cinq failles hors lot.

1. Rejouer le pentest local, `npm run test:pending` et `npm run test:mutations`
   sur la base locale (impossible dans la session qui a fait ces commits :
   ni Flutter, ni images Docker de Supabase).
2. Avec accord : `supabase db push`, puis déploiement de `billing-portal`,
   puis PR et fusion. Jamais de `db push` pendant la CI « Base de données ».

Hors de ce lot (branche `en-tetes-et-plafond-invitations`) :

* #69, #77 : HSTS posé sur le site et l’application.
* #64 : `invite-user` appelle `create_invitation_rate_limited` (migration
  `20261215090000`), qui refuse au-delà de dix invitations par heure et par
  compte (429, `rate_limited`). **Ordre : `db push` d’abord, puis déploiement
  de `invite-user`** ; l’inverse casse toute invitation.
* #68, #70 : la CSP complète est servie en `Report-Only`. Essayer connexion,
  paiement, justificatif et PDF, lire la console, puis la passer en
  `Content-Security-Policy` et retirer les deux entrées de `known.json`.

## Commandes de test

```bash
# Application. À lancer avant les tests base : elle exporte la matrice
# des permissions que ceux-ci comparent.
cd apps/app
dart format --output=none --set-exit-if-changed lib test && flutter analyze && flutter test

# Site public (jamais pendant `next dev`).
cd apps/web
npm run format && npm run lint && npm run typecheck && npm run build

# Base : contre une base LOCALE, une passe à la fois.
cd supabase/tests
export SUPABASE_DB_URL='postgresql://postgres:postgres@127.0.0.1:54322/postgres?sslmode=disable'
npm run test:pending     # joue les migrations en attente, puis annule tout
npm run test:mutations
npm run test:functions
```

Ne pas lancer `test:pending` contre la production : il verrouillerait ses
tables. Le harnais le refuse ; ne pas passer outre.
