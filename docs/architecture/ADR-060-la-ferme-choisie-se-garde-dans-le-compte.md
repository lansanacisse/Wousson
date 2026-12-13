# ADR-060 : La ferme choisie se garde dans le compte

**Statut** : acceptée
**Date** : 2026-12-12
**Liée à** : [ADR-008](ADR-008-supabase-source-unique.md), [ADR-035](ADR-035-accueil-personnalisable.md), [ADR-042](ADR-042-le-responsable-ouvre-ses-fermes.md)

## Contexte

Un responsable qui tient plusieurs fermes choisit celle sur laquelle il
travaille. Ce choix ne vivait qu’en mémoire : après un rechargement de la
page, ou à la réouverture de l’application, il revenait à la ferme par
défaut, la plus ancienne. La recette du 12 décembre 2026 l’a relevé : un
responsable qui suit surtout sa deuxième ferme la resélectionne à chaque
ouverture, et une saisie faite trop vite part dans la mauvaise ferme.

L’ADR-008 interdit de garder sur l’appareil ce qui n’est pas la langue de
l’écran de connexion. L’ADR-035 a déjà répondu à la même question pour
l’accueil : le choix vit dans le compte.

## Décision

**La dernière ferme choisie vit dans le compte, pas sur l’appareil.** Une
table `farm_selections`, une ligne par membre et par organisation : la
ferme choisie. Le même choix sur téléphone et sur ordinateur.

**L’écriture passe par une fonction, la lecture par RLS.** Comme pour
l’accueil, `set_selected_farm(p_farm_id)` écrit la ligne de l’appelant,
dans l’organisation de la ferme, et refuse une ferme hors de son
périmètre. Aucune policy d’écriture.

**Une ferme qui n’est plus accessible retombe sur la ferme par défaut.**
La policy de lecture ne rend la ligne que si la ferme figure encore dans le
périmètre de l’appelant. Une ferme supprimée emporte la ligne ; un
gestionnaire détaché de la ferme ne la voit plus. Sans ligne visible,
l’application ouvre la ferme par défaut, comme aujourd’hui.

## Ce que cette décision ne fait pas

Elle ne change ni le périmètre ni les droits : RLS refuse toujours les
données d’une ferme hors de portée, quelle que soit la ligne enregistrée.
Elle ne concerne que la ferme ouverte à l’arrivée.

## Les neuf questions

| Question | Réponse |
| --- | --- |
| Multi-tenant | `organization_id` sur la ligne, celle de la ferme ; clé étrangère `(farm_id, organization_id)`. |
| Idempotent | Une ligne par `(user_id, organization_id)`, écrite par `on conflict do update`. |
| RLS | Lecture de sa seule ligne, et seulement si la ferme est accessible ; écriture par la fonction seulement. |
| Web / Android / iOS | Le même appel sur les trois. |
| Testable | Fonction et policy testées en transaction annulée. |
| Auditable | Sans objet : une préférence d’affichage, pas une donnée de gestion. |
| Abonnements | Sans effet : choisir sa ferme reste permis en lecture seule. |
| Réseau tombé | L’enregistrement échoue sans bloquer : la ferme choisie reste ouverte pour la session. Une lecture échouée ouvre la ferme par défaut. |
| Deux appareils | Le dernier choix l’emporte ; chaque appareil relit la ligne à l’ouverture. |
