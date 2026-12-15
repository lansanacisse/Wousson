# Reprise

État au 15 décembre 2026.

## En production

Tout ce qui est sur `main` jusqu'à la PR #108 : migrations jusqu'à
`20261215200000`, `whatsapp-webhook` redéployé le 15/12. Aucune PR ni
branche ouverte. main et la production sont identiques.

Derniers ajouts :

* Le robot WhatsApp répond aux questions sur les chiffres, en texte ou en
  vocal, en français ou en anglais (ADR-065) : œufs, cassés, mortalité,
  effectif, taux de ponte, comparaison. Ni argent, ni stocks.
* La langue du message gagne ; transcription par Groq, secours OpenAI
  possible mais non configuré (`STT_FALLBACK_*` absents) (ADR-056).
* Policies évaluées une fois par requête : Marges passe de 8 s à 0,25 s.

## Restent ouverts

* **CSP en mode bloquant (#68, #70).** Aucune violation sur les pages
  parcourues. Restent à essayer, console ouverte : connexion, ajout d'un
  justificatif photo, fenêtre de paiement Paddle (application et page de
  paiement du site).
* **Paddle : activer `adjustment.*`.** Le remboursement d'un ancien
  paiement ne coupe plus l'accès (migration `20261214090000`).
* **Tandian Badiar Farm : aucune pondeuse déclarée.** Le taux de ponte et
  l'effectif restent vides, dans l'application comme sur WhatsApp.
* **Capture du site `apps/web/src/assets/screens/collecte.webp`** : montre
  encore le compteur « Sales », retiré par l'ADR-053. À refaire depuis
  l'application.
* **Deux clics sans effet sur « Enregistrer »** dans la feuille de collecte,
  vus une fois en recette, jamais reproduits.

## Gros chantiers, mis de côté le 15/12

* WhatsApp lot 2 : saisir les dépenses (achat d'aliment compris) et les
  ventes d'œufs. ADR d'abord.
* WhatsApp lecture v2 : l'argent et les stocks. Amendera l'ADR-065.
* Publication sur les stores : en pause (Web seulement).

## Commandes de test

```bash
# Application. À lancer avant les tests base : elle exporte la matrice
# des permissions que ceux-ci comparent.
cd apps/app
dart format --output=none --set-exit-if-changed lib test && flutter analyze && flutter test

# Site public (jamais pendant `next dev`).
cd apps/web
npm run format && npm run lint && npm run typecheck && npm run build

# Base : vise la production par défaut. Une passe à la fois.
cd supabase/tests
npm test
```

`npm run test:pending` refuse de verrouiller une table de production ; une
migration qui touche des policies existantes se teste sur une pile locale
(`SUPABASE_DB_URL`).
