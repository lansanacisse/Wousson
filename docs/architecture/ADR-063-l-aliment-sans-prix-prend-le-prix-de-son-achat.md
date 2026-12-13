# ADR-063 : L’aliment sorti sans prix prend le prix de l’achat qui suit

**Statut** : acceptée
**Date** : 2026-12-13
**Amende** : [ADR-045](ADR-045-le-cout-suit-la-consommation.md) (« l’aliment sorti sans prix connu est compté à zéro », et son amendement du 12 décembre)
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-010](ADR-010-suivi-par-periode.md), [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-036](ADR-036-l-achat-d-aliment-entre-en-stock.md), [ADR-051](ADR-051-les-exports-du-responsable.md)

## Contexte

L’ADR-045 valorise chaque sortie d’aliment au coût moyen pondéré des entrées
valorisées de l’article, à la date de la sortie. Une ferme qui démarre sur
Wousson déclare souvent son stock initial sans prix : elle ne le connaît plus.
Tant qu’aucun achat n’est saisi, toutes ses sorties, rations comprises, sont
comptées à zéro dans la marge, et depuis le 12 décembre le coût par alvéole
de ces jours dit « Non calculé ».

La recette du 12 décembre 2026 l’a montré : 300 kg d’aliment pondeuse sortis
d’un stock initial sans prix, puis un achat avec prix. Les 300 kg restent
« sans prix » pour toujours, alors que l’éleveur sait ce que vaut son aliment :
le prix auquel il vient de le racheter. Le 13 décembre, il a décidé que ces
sorties pèsent au prix de cet achat.

## Décision

**Une sortie d’aliment qui n’a aucun prix à sa date prend le prix unitaire de
la première entrée valorisée qui la suit, pour le même article.** L’article
appartient à une ferme : même article veut dire même ferme. « La première » se
lit par date (`occurred_on` strictement après la sortie), puis par ordre
d’enregistrement. Une entrée valorisée est un achat, un ajustement d’entrée ou
un transfert reçu qui porte un prix dans la devise lue, et dont la quantité
nette de ses corrections reste positive : un achat entièrement annulé ne
prête pas son prix. Dans les faits, c’est l’achat qui suit.

C’est le prix de cette entrée, pas une moyenne : l’aliment sorti avant
l’achat est réputé valoir ce que l’éleveur l’a payé ensuite.

**Une sortie qui a déjà un coût moyen à sa date ne change pas.** La règle ne
touche que ce qui valait zéro faute de prix. Une sortie d’un jour où le stock
mélange une entrée sans prix et une entrée valorisée garde le coût moyen des
seules entrées valorisées, comme avant.

**Rien n’est stocké (ADR-003, ADR-010).** Tant qu’aucun achat valorisé ne
suit, la sortie reste sans prix : comptée à zéro dans la marge, signalée par
l’écran, et le coût par alvéole de la période reste « Non calculé ». Dès qu’un
achat arrive, le calcul suivant la valorise, sans geste ni reprise.

**Un mois clos ne bouge pas (ADR-016).** La clôture ne photographie aucun
total, et l’ADR-016 promet qu’un mois clos se recalcule à l’identique pour
toujours. Or le prix emprunté peut venir d’une entrée datée après la clôture.
D’où deux règles, toutes deux lues sur `period_closures.closed_at` :

* une sortie d’un mois clos n’emprunte qu’une entrée **enregistrée avant la
  clôture**, nette des seules corrections enregistrées avant elle. Le mois
  clos montre pour toujours ce qu’il montrait au moment de la clôture ;
* un mois **clos avant la mise en ligne de cette règle** garde la règle
  d’alors : ses sorties sans prix restent à zéro. La date de mise en ligne est
  celle où la migration s’applique, et elle ne change plus.

Pour que la première règle ne repose pas sur une valeur fournie par le client,
`inventory_movements.created_at` est désormais posé par le serveur à
l’insertion, quelle que soit la valeur envoyée.

## Effets

* **Coût par alvéole** : il n’est plus « Non calculé » quand toute la
  quantité sortie a trouvé un prix, à sa date ou par l’achat qui suit. Il le
  reste s’il demeure de l’aliment pondeuse ou commun sans aucun prix.
* **Marge** : `finance_by_period.margin` lit la même valorisation. Les sorties
  qui empruntent un prix y pèsent désormais ; la marge des mois ouverts
  concernés baisse d’autant.
* **« Aliment sorti sans prix »** (`unvalued_feed`) ne compte plus que ce qui
  n’a trouvé aucun prix. Le message de l’écran Marges reste juste.
* **Exports et bilan** : le bilan mensuel, son PDF et les indicateurs lisent
  `production_cost_by_period` ; ils suivent sans changement de code. Le CSV
  des écritures (ADR-051) liste des mouvements, pas des coûts : il ne change
  pas.
* Les signatures de `app.feed_outflow_value` et de
  `production_cost_by_period` ne changent pas : aucune modification de
  l’application.

## Vérifications

Migration `20261213100000_l_aliment_sans_prix_prend_le_prix_de_son_achat`,
vérifications dans `supabase/tests/prix-de-l-achat-suivant.test.mjs` :
stock initial sans prix, 300 kg sortis, coût inconnu ; un achat à 5 000 l’unité
arrive, les 300 kg pèsent 1 500 000 et le coût par alvéole se calcule ; un mois
clos avant l’achat garde son « Non calculé ».
