# ADR-066 : Le site répond aux recherches des éleveurs

**Statut** : proposée
**Date** : 2026-12-22
**Liée à** : [ADR-022](ADR-022-deux-langues-francais-et-anglais.md), [ADR-023](ADR-023-inscription-en-libre-service.md), [ADR-031](ADR-031-pas-de-demonstration.md)

## Contexte

Du 25 novembre au 20 décembre 2026, Search Console compte 70 affichages et
2 clics pour wousson.com, tous sur la marque ou ses fautes de frappe. Aucune
requête métier (« logiciel élevage pondeuses », « taux de ponte ») n’affiche
le site.

La page Fonctionnalités tient en 120 mots et ses anciennes pages de domaine
ont été retirées. Aucune page ne répond donc à une recherche précise.

## Décision

**Six pages de fonctionnalité, une par besoin**, sous
`/fonctionnalites/[page]` : ponte, cheptel et mortalité, aliment, ventes et
dépenses, coût et rentabilité, plusieurs fermes. Une page n’existe que si
elle répond à une recherche distincte ; l’accueil porte la requête
principale, sans page concurrente. Les anciennes adresses de domaine
redirigent vers la page correspondante.

**Un article peut publier une formule du métier**, avec sa source : taux de
ponte, ration, mortalité, coût de revient. C’est du savoir public. La règle
du README tient pour le produit : le site ne dit pas comment Wousson calcule.

**Les exemples chiffrés se disent fictifs.** Aucun client, avis, note ni
nombre d’utilisateurs n’est inventé, dans le texte comme dans les données
structurées.

**Les données structurées se déduisent du contenu affiché** et du même
`PRICE` que la page Tarifs. Pas de `FAQPage` : Google réserve ce résultat aux
sites officiels de santé et d’administration.

**L’application ne s’indexe pas** : `X-Robots-Tag: noindex` sur
app.wousson.com. Ne pas la bloquer par `robots.txt`, sinon l’en-tête ne
serait jamais lu.

## Révision du 23 décembre 2026 : moins de pages, plus courtes

Le site comptait 48 pages par langue, dont 22 pour le guide et le centre
d’aide, qui se répétaient.

* **Une seule aide.** Les gestes du guide rejoignent la rubrique du centre
  d’aide qui en traite les blocages. `/guide` et ses parcours redirigent.
* **Quatre articles**, chacun une question et son calcul : taux de ponte,
  aliment, mortalité, coût d’une alvéole. Un article qui résume les autres ou
  qui présente le produit n’a pas sa place au blog.
* **Une page de fonctionnalité ne décrit pas le problème de l’éleveur** : il
  le connaît. Elle dit ce que fait l’outil, avec un exemple.
* **Pas de rythme de publication.** Une page s’ajoute quand une question
  réelle n’a pas de réponse.

## Conséquences

* Chaque page existe dans les deux langues ; `content/index.ts` refuse une
  page, une rubrique liée ou un article manquant.
* Les adresses anglaises gardent leurs segments français (ADR-022).
* Le site ne mesure toujours pas son audience. L’ajouter demande de revoir
  la politique relative aux cookies : décision de l’éditeur.
