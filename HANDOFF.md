# Reprise

État au 15 décembre 2026.

## En production

Tout ce qui est sur `main` jusqu'à la PR #104 : migrations jusqu'à
`20261215090000`, fonctions `invite-user` (v26) et `billing-portal` (v19),
application et site publiés. HSTS et CSP en observation (`Report-Only`) sur
les deux surfaces. Seuls #68 et #70 restent ouverts.

## Branche `fin-recette-15-12`

* Le CSV se télécharge sur le Web en `text/csv` (il partait en
  `application/pdf` par `Printing.sharePdf`).
* « Enregistrer la correction » ne défile plus avec les champs de
  « Corriger la collecte ».

## Constats de la recette du 15/12

* **Marges en timeout : défaut réel**, pas un effet de la CI. Ferme Recette
  Nord dépasse 8 s même sur un mois (25 mouvements de stock seulement).
  Cause : `app.has_farm_access(farm_id)` est évaluée ligne par ligne dans 26
  policies (0,6 ms l'appel, 5 000 appels = 3 s), et les fonctions de coût
  (`item_unit_cost`, `item_next_unit_cost`, `feed_outflow_value`) relisent
  les mouvements sous RLS pour chaque sortie. Correctif envisagé, non fait :
  policies en `farm_id = any ((select app.current_user_farm_ids())::uuid[])`
  (évalué une fois par requête), ce qui demande `execute` sur
  `app.current_user_farm_ids()` pour `authenticated` et touche toutes les
  tables métier. À décider.
* Coût par alvéole « Non calculé » sur Recette Sud : voulu. 37,8 kg
  d'aliment pondeuse sont sortis sans prix (ADR-063).
* Le test du plafond a créé 10 comptes `recette-plafond-*@example.invalid`
  dans l'authentification de production (`inviteUserByEmail` crée le
  compte ; révoquer l'invitation ne le supprime pas).

## CSP en mode bloquant (#68, #70)

Aucune violation sur les pages parcourues. Restent à essayer, console
ouverte, avant de remplacer `Content-Security-Policy` par la politique en
observation : connexion, ajout d'un justificatif photo, fenêtre de paiement
Paddle (application et page de paiement du site).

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
