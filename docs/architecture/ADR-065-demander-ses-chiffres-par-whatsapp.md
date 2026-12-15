# ADR-065 : Demander ses chiffres par WhatsApp

**Statut** : acceptée
**Date** : 2026-12-15
**Amende** : [ADR-052](ADR-052-saisir-par-whatsapp.md), qui limitait WhatsApp à la saisie
**Liée à** : [ADR-056](ADR-056-saisir-par-message-vocal.md), [ADR-010](ADR-010-suivi-par-periode.md), [ADR-021](ADR-021-le-cheptel-se-compte-en-deux-categories.md), [ADR-053](ADR-053-un-oeuf-est-bon-ou-casse.md), [ADR-064](ADR-064-la-lecture-de-l-argent-suit-les-blocs.md), [ADR-009](ADR-009-la-ferme-porte-le-cheptel.md)

## Contexte

Un membre relié saisit sa collecte par WhatsApp, en texte ou en vocal, en
français ou en anglais (ADR-052, ADR-056). Pour savoir combien d’œufs la
semaine a donnés, il doit encore ouvrir l’application. Il veut le demander
au robot, comme il dicte sa collecte, et recevoir une réponse juste, courte
et dans sa langue.

Une réponse fausse ferait plus de tort qu’une absence de réponse, et une
réponse qui laisse voir la ferme d’une autre organisation serait une faute
de sécurité. Le robot n’invente donc rien : il ne répond qu’aux questions
que la base sait trancher, par des requêtes écrites à l’avance.

## Décision

### Six intentions, rien d’autre

| Intention | Exemple | Ce qui est rendu |
| --- | --- | --- |
| `eggs` | « combien d’œufs cette semaine ? », « how many eggs yesterday? » | Œufs collectés (total, cassés compris), en alvéoles |
| `broken` | « combien de cassés le mois dernier ? », « broken eggs this month » | Œufs cassés et leur part du total |
| `deaths` | « pondeuses mortes cette semaine », « how many layers died » | Pondeuses mortes, et réformées |
| `layers` | « combien de pondeuses ? », « how many layers do I have » | Pondeuses présentes aujourd’hui, ou à la fin de la période citée |
| `rate` | « taux de ponte hier », « laying rate last week » | Taux de ponte, formule de l’application |
| comparaison | « cette semaine par rapport à la semaine dernière », « eggs this month vs last month » | Les deux valeurs et l’écart, pour `eggs`, `broken`, `deaths`, `rate` |

Une question hors de cette liste (ventes, argent, stocks, aliment) reçoit
la liste des questions possibles. Une question sans intention reconnue
(« combien ? ») reçoit une demande de précision. Le robot ne devine pas.

Les œufs perdus n’existent pas à part des cassés : depuis l’ADR-053, un œuf
ramassé est bon ou cassé.

### Les périodes

Aujourd’hui, hier ; cette semaine, la semaine dernière ; ce mois-ci, le mois
dernier ; les N derniers jours (aujourd’hui compris, N ≤ 366) ; une date
précise (« le 12 décembre », « 12/12 », « December 12 »). En français et en
anglais.

* La semaine commence le lundi. « Aujourd’hui » est celui du fuseau de
  l’organisation (`organizations.timezone`).
* Une période qui touche le futur s’arrête à aujourd’hui ; une date future
  est refusée (ADR-015).
* Sans période citée, la question porte sur aujourd’hui, et la réponse le
  dit.
* La période réellement couverte est toujours écrite dans la réponse :
  « Cette semaine (du lun. 14 au mar. 15 déc.) ».

**La comparaison** prend le même nombre de jours dans la période
précédente : cette semaine jusqu’à mardi contre lundi et mardi de la
semaine dernière, ce mois-ci jusqu’au 15 contre les 15 premiers jours du
mois dernier, les 7 derniers jours contre les 7 d’avant, hier contre
avant-hier. Une période close se compare entière à la précédente : le
mois dernier contre tout le mois d’avant, la semaine dernière contre
celle d’avant. Les deux périodes sont écrites. L’effectif ne se compare
pas : c’est un état, pas un cumul.

### Les chiffres

Une seule fonction SQL, `public.whatsapp_figures(p_from, p_to)`, écrite à
l’avance. Elle rend une ligne par ferme visible : œufs, cassés, jours de
collecte, pondeuses-jours des jours de collecte, pondeuses mortes,
réformées, pondeuses à la fin de la période, et si la ferme a jamais
déclaré une pondeuse.

* **Le taux de ponte** est celui de l’application (`production_by_period`) :
  œufs ÷ somme des pondeuses présentes les jours où une collecte existe.
  Le robot et l’écran Ponte affichent le même chiffre. Plusieurs fermes :
  somme des œufs ÷ somme des pondeuses-jours, sur les fermes qui ont des
  pondeuses.
* **Plusieurs fermes** : le total, puis une ligne par ferme. Une ferme
  citée limite la réponse à celle-là.
* **Des jours sans collecte** dans la période sont signalés : « Aucune
  collecte saisie hier », « Nord : 2 jours sans collecte ».
* **Sans pondeuse déclarée**, l’effectif et le taux ne rendent ni 0 % ni
  une erreur : la réponse le dit et invite à les saisir dans l’application.

### La sécurité, appliquée par le serveur

1. **La fonction est en `security invoker`** et la fonction Edge l’appelle
   **au nom du membre**, dans la même transaction que ses saisies : rôle
   `authenticated`, identité du membre (ADR-052). La RLS de `farms`,
   `egg_collections` et `livestock_events` ne laisse passer que les fermes
   de `app.current_user_farm_ids()` : toutes celles de l’organisation pour
   le responsable, les fermes rattachées pour les autres.
2. **L’organisation et les fermes ne viennent jamais du message.** Le
   message ne fournit qu’une intention, une période et, au plus, un nom de
   ferme. Ce nom n’est cherché que parmi les fermes que la fonction a
   rendues : la ferme d’une autre organisation n’y figure pas, et la
   réponse est « je ne trouve pas cette ferme », sans rien en dire.
3. **Aucun SQL n’est composé à partir du message.** La compréhension rend
   un objet validé (intention connue, période valide) ; seules ses dates
   passent, en paramètres, à la fonction.
4. Tout membre relié et actif peut demander, quel que soit son bloc de
   gestes : la collecte et le cheptel se lisent par tout membre
   (ADR-064). L’argent n’est pas dans cette version.

### La compréhension

Par règles, comme l’analyseur de saisie : prévisible, testable, gratuite.
Une question se reconnaît à ses mots (« combien », « quel », « taux »,
« how many », « what », « ? », « par rapport », « vs ») ; « 240 œufs hier »
reste une saisie. Elle passe avant la saisie, et même pendant une saisie
guidée ou en attente de OUI, qui restent intactes. Un vocal transcrit suit
le même chemin.

### La langue

Celle de l’ADR-056 : la langue du message, sinon la dernière du numéro,
sinon le profil. Nombres à la façon de la langue (12 450, 12,450), dates
lisibles (« lun. 14 déc. », « Mon 14 Dec »).

### Le journal

Intention, période résolue, langue, durée, succès ou échec. Jamais le texte
du message, les chiffres rendus ni le numéro en clair.

## Conséquences

* WhatsApp lit désormais des chiffres. L’ADR-012 reste vraie : rien ne part
  sans message du membre.
* Une question vocale consomme une transcription, comme une saisie vocale,
  dans le même plafond de 20 par jour. Un membre sans le bloc Collecte peut
  désormais envoyer un vocal pour poser une question ; un vocal qui n’est
  pas une question reçoit, comme avant, le refus de son rôle.
* Une intention nouvelle demande ses mots, son texte, sa requête et ses
  tests, dans les deux langues.

## Vérifications

* Fonctions pures (`deno test`) : chaque intention en français et en
  anglais, en texte et en vocal transcrit ; chaque période, passages de
  mois et d’année compris ; comparaison ; hors liste, ambiguë, sans
  données, sans pondeuses ; ferme d’une autre organisation.
* Tests base : la fonction rend les mêmes chiffres qu’un calcul de
  référence sur des données de test ; un membre de l’organisation A
  n’obtient jamais une ferme de B ; un gestionnaire ne voit que ses fermes
  rattachées ; `anon` ne l’exécute pas.
