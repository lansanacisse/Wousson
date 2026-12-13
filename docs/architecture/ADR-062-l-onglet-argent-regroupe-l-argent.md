# ADR-062 : L’onglet Argent regroupe ventes, dépenses, créances et marges

**Statut** : acceptée
**Date** : 2026-12-13
**Amende** : [ADR-032](ADR-032-le-responsable-ouvre-sur-l-accueil.md), sections « Décision » (onglet Argent) et « Conséquences » (rattachements à l’accueil)
**Liée à** : [ADR-005](ADR-005-navigation-par-role.md), [ADR-007](ADR-007-navigation-web-groupee.md), [ADR-010](ADR-010-suivi-par-periode.md), [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-035](ADR-035-accueil-personnalisable.md)

## Contexte

L’ADR-032 a donné au responsable cinq onglets : Accueil, Cheptel, Ponte,
Argent, Compte. Argent ouvrait la liste des ventes, et « Dépenses,
Créances, Marges et Bilan se rattachent à l’accueil ».

La recette du 13 décembre 2026 a montré ce que coûte ce rattachement. Le
responsable touche « Total des créances » sur l’accueil : la liste
s’ouvre, mais l’onglet marqué reste Accueil. Il revient ensuite sur
Argent pour la retrouver : il n’y voit que les ventes, et une rangée de
raccourcis en tête de liste qu’il ne reconnaît pas comme une navigation.
Dépenses et Créances figuraient en plus dans « Autres fonctionnalités »,
ce qui faisait trois chemins pour un même écran, sans qu’aucun ne dise où
il se trouve.

## Décision

**L’onglet Argent regroupe quatre rubriques : Ventes, Dépenses, Créances,
Marges.** Ouvrir l’une d’elles, d’où que l’on vienne, marque l’onglet
Argent.

**Sur téléphone et sur le rail (moins de 1200 px), une ligne de rubriques
sous la barre haute.** Quatre libellés côte à côte, la rubrique affichée
soulignée en bleu, les autres en gris. Toucher une rubrique ouvre son
écran. C’est un composant du design system, `WoussonSectionBar` : il
prend la largeur de chaque mot et défile sur le côté s’il manque de place,
plutôt que de tronquer « Créances » comme le ferait un `SegmentedButton` à
parts égales. Les rubriques restent des routes (`/sales`, `/expenses`,
`/receivables`, `/margins`) : une adresse se partage, le retour du
navigateur fonctionne, rien ne change pour le routeur ni la redirection.

**Argent s’ouvre sur les ventes.** Toucher l’onglet dans la barre ouvre
toujours `/sales`, comme aujourd’hui : c’est la rubrique la plus
fréquente, et un onglet qui s’ouvrirait ailleurs selon la dernière visite
ne dirait plus où il mène.

**Les rubriques sont une propriété de l’onglet, pas de la route.** L’onglet
Argent du responsable déclare `sections` dans `navigation_layout.dart`.
`parentTab`, qui appartient à la route, ne pouvait pas le dire :
`/expenses` est un onglet chez le gestionnaire et une rubrique d’Argent
chez le responsable. L’onglet marqué se calcule ainsi, dans cet ordre :
l’écran est un onglet ; il est une rubrique d’un onglet de la barre ; il
déclare un onglet parent que le rôle possède ; sinon Compte.

**Chaque rubrique se filtre par `access.can`, jamais par rôle.** Une
rubrique s’affiche si la permission de sa route est accordée :
`finance.read` pour Ventes, Dépenses et Créances, `reports.read` pour
Marges. Un membre sans `reports.read` voit trois rubriques ; s’il n’en
reste qu’une, la ligne disparaît, car un sélecteur à une case ne choisit
rien. L’onglet Argent lui-même exige toujours `finance.read`.

**La période suit d’une rubrique à l’autre.** Les ventes de novembre
mènent aux dépenses de novembre : changer de rubrique ne change pas de
question. La ligne transmet la période choisie (`SelectedPeriod.carry`).
Ailleurs, rien ne change : une carte de l’accueil ouvre sa liste sur sa
propre période, comme avant, et changer d’onglet revient au mois en
cours.

**Les cartes de l’accueil ouvrent leurs listes sous Argent.** Elles ne
changent pas de destination : ventes, marges, créances. C’est l’onglet
marqué qui change, et la ligne de rubriques qui apparaît.

**Dépenses, Créances et Marges quittent « Autres fonctionnalités » chez le
responsable.** Elles sont à une touche sous Argent : un seul chemin vers
chaque chose (ADR-005). Le gestionnaire, qui n’a pas d’onglet Argent, y
garde Créances.

**Le Bilan reste dans « Autres fonctionnalités ».** Il se clôt une fois
par mois, à une date qu’on décide (ADR-016) : c’est un geste qu’on va
chercher, pas une liste qu’on parcourt. Le mettre en cinquième rubrique
élargirait la ligne au-delà de 375 px pour un écran ouvert douze fois par
an.

**Sur grand écran (1200 px et plus), rien ne change.** La barre latérale
porte déjà le bloc Finances, qui nomme chaque écran (ADR-007). Une ligne
de rubriques au-dessus répéterait la barre latérale à quelques
centimètres.

**Le gestionnaire ne change pas.** Ses onglets Ventes et Dépenses restent
deux onglets, deux gestes à deux moments de la journée (ADR-005). Aucun
de ses onglets ne déclare de rubriques.

## Ce que cette décision ne fait pas

Elle ne change aucune permission, aucune policy, aucun chiffre. Elle ne
crée aucun écran : elle range ceux qui existent sous l’onglet dont ils
parlent.

## Conséquences

* `/expenses`, `/receivables` et `/margins` ne déclarent plus
  `parentTab: '/home'`. Leur rattachement vient de l’onglet Argent.
* Les raccourcis en tête de la liste des ventes ne s’affichent plus chez
  le responsable : la ligne de rubriques les remplace. Le gestionnaire y
  garde celui des créances.
* `extrasFor` écarte une rubrique d’un onglet de la barre, comme il
  écarte un écran rattaché.
* Le marqueur de l’onglet se calcule dans `selectedTabIndex`, testé sans
  monter l’application.

## Les neuf questions

| Question | Réponse |
| --- | --- |
| Multi-tenant | Sans objet : navigation seule, aucune donnée nouvelle. |
| Idempotent | Sans objet : aucune écriture. |
| RLS | Inchangée. Une rubrique masquée ne retire aucun droit ; une rubrique affichée à tort serait refusée par le routeur, puis par PostgreSQL. |
| Web / Android / iOS | La largeur décide, jamais la plateforme : ligne de rubriques sous 1200 px, barre latérale au-delà. |
| Testable | Onglet marqué, rubriques par permission, période transmise et cartes de l’accueil, en tests unitaires et de widgets. |
| Auditable | Sans objet. |
| Abonnements | Sans effet : lire ses listes reste permis en lecture seule. |
| Réseau tombé | Chaque rubrique est l’écran existant, qui dit déjà qu’il ne peut pas lire. La ligne de rubriques ne lit rien. |
| Deux appareils | Sans objet. |

## Vérifications

* `test/app/money_tab_test.dart` : onglet marqué pour chaque rubrique,
  barre du gestionnaire inchangée, rubriques filtrées par permission, carte
  de l’accueil vers Créances et Marges, période transmise d’une rubrique à
  l’autre, aucune ligne de rubriques sur grand écran.
* `navigation_layout_test.dart` et `mobile_surface_test.dart` : surface
  du responsable, et aucun écran perdu en quittant « Autres
  fonctionnalités ».
