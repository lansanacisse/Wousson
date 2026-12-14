# ADR-064 : La lecture de l'argent suit les blocs

**Statut** : acceptée
**Date** : 2026-12-14
**Amende** : [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md), section « La lecture ne change pas »
**Liée à** : [ADR-048](ADR-048-le-justificatif-suit-la-depense.md), [ADR-049](ADR-049-le-carnet-des-partenaires.md), [ADR-050](ADR-050-la-relance-part-du-telephone.md), [ADR-012](ADR-012-alertes-calculees-a-la-demande.md)
**Tickets** : #58 à #62

## Contexte

L'ADR-027 a confié l'écriture à quatre blocs et laissé la lecture à tout
membre actif. Elle le disait elle-même : cacher les finances à un ramasseur
serait « une décision à part, si le besoin se présente ».

Le besoin s'est présenté au pentest. Un membre qui ne porte que le bloc
Collecte lit les ventes et leurs clients, les encaissements, les relances,
les dépenses et leurs justificatifs, le carnet des partenaires, la marge
(#58 à #62). Le ramasseur que l'ADR-027 voulait protéger de la caisse en
connaît chaque montant.

Le ticket #63, sur l'abonnement, relève de la même idée mais se règle à
part : seul le responsable et l'équipe le lisent.

## Décision

**La lecture de l'argent suit les blocs. Celle du terrain ne change pas.**

| Donnée | Qui la lit |
| --- | --- |
| Ventes, encaissements, relances | le responsable, ou un membre du bloc Ventes |
| Dépenses et leurs justificatifs | le responsable, ou un membre du bloc Dépenses |
| Carnet des partenaires | le responsable, ou un membre de l'un des deux blocs |
| Marge et coût de production | le responsable, ou un membre des deux blocs |
| Collecte, cheptel, stocks | tout membre actif, comme avant |

Le responsable lit tout par son rôle : il décide, il doit voir. Un
gestionnaire sans aucun bloc, l'associé ou le comptable de l'ADR-027, ne lit
plus l'argent. Pour le lui montrer, on lui attribue le bloc en lecture et en
écriture : il n'y a pas de bloc en lecture seule, pour la raison qui fait
refuser les cases par geste.

Les stocks restent lisibles par tous : la sortie d'aliment fait partie du
terrain, et la quantité seule ne dit pas l'argent.

### En base

* `app.can_read_sales(organization_id)` et
  `app.can_read_expenses(organization_id)` : rôle responsable, ou bloc.
* Les policies de lecture de `sales`, `payments`, `receivable_reminders`,
  `expenses` et `contacts` les appellent. `app.can_read_attachment_entry`
  aussi : un justificatif suit son écriture.
* Une alerte de créance ne se crée plus pour qui ne lit pas les ventes, et
  celles déjà reçues ne se lisent plus. Aucune ligne n'est effacée.
* `finance_by_period` ne compte que ce que l'appelant lit. Une marge calculée
  sur la moitié des chiffres serait fausse sans le dire : elle exige donc les
  deux blocs. Hors RLS, une tâche serveur lit tout.

### Dans l'application

`finance.read` se scinde en `sales.read` et `expenses.read`. Chaque bloc
ajoute sa permission de lecture ; l'onglet Argent et ses rubriques suivent,
comme toute la navigation depuis l'ADR-005.

## Conséquences

**Un gestionnaire existant ne perd rien.** Il a reçu les quatre blocs à la
migration de l'ADR-027 et lit donc tout. Seul un membre à qui le responsable
a retiré des blocs voit sa lecture se réduire, ce qui est l'objet.

**La migration et la version de l'application se livrent ensemble.** Un
ancien build lit encore `finance.read` : il afficherait l'onglet Argent à un
ramasseur, que la base laisserait vide. Ordre : `db push`, puis le build,
comme pour l'ADR-027.

**Le contrat de parité couvre la lecture**, profil par profil : un
gestionnaire par bloc, un sans bloc, un responsable sans bloc.

## Vérifications

* Un membre du seul bloc Collecte ne lit ni vente, ni encaissement, ni
  relance, ni dépense, ni justificatif, ni carnet, ni marge.
* Un membre du bloc Ventes lit les ventes et le carnet, pas les dépenses.
* Un membre du bloc Dépenses lit les dépenses, leurs justificatifs et le
  carnet, pas les ventes.
* Le responsable sans bloc lit tout.
* Tout membre lit encore la collecte, le cheptel et les stocks.
* Une alerte de créance n'atteint que qui lit les ventes.
