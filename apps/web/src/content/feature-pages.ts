/**
 * Les pages de fonctionnalité : une par besoin que les éleveurs cherchent
 * (ADR-066).
 *
 * UNE PAGE, UNE RECHERCHE. Deux pages qui répondraient à la même question
 * se feraient concurrence : on complète la première. L’accueil porte
 * « logiciel de gestion d’élevage de poules pondeuses », aucune page ici.
 *
 * SEUL CE QUI EST EN SERVICE FIGURE ICI, comme dans `features.ts`. Un
 * exemple chiffré se dit exemple : aucun client n’est cité ni inventé.
 */

import type { ScreenKey } from './screens';

type Titled = { readonly title: string; readonly body: string };

export type FeaturePage = {
  readonly slug: string;
  /** Le nom court : fil d’Ariane, liens depuis les autres pages. */
  readonly name: string;
  readonly meta: { readonly title: string; readonly description: string };
  readonly title: string;
  readonly lead: string;
  readonly problemTitle: string;
  readonly problem: readonly string[];
  readonly solutionTitle: string;
  readonly solution: readonly Titled[];
  readonly exampleTitle: string;
  readonly example: readonly string[];
  readonly faq: readonly {
    readonly question: string;
    readonly answer: readonly string[];
  }[];
};

/**
 * Ce qui entoure une page : le domaine dont elle détaille le bloc, sa
 * capture, et ses prolongements. Par slug, donc commun aux deux langues ;
 * `content/index.ts` vérifie que chaque cible existe.
 */
export const FEATURE_PAGE_LINKS: Readonly<
  Record<
    string,
    {
      readonly domains: readonly string[];
      readonly screen?: ScreenKey;
      readonly guides: readonly string[];
      readonly articles: readonly string[];
      readonly pages: readonly string[];
    }
  >
> = {
  'suivi-production-oeufs': {
    domains: ['production'],
    screen: 'saisie',
    guides: ['enregistrer-les-collectes', 'suivre-la-production'],
    articles: ['calculer-le-taux-de-ponte', 'tenir-la-collecte-au-quotidien'],
    pages: ['gestion-cheptel-avicole', 'cout-production-rentabilite'],
  },
  'gestion-cheptel-avicole': {
    domains: ['cheptel'],
    screen: 'cheptel',
    guides: ['gerer-le-cheptel', 'enregistrer-les-mortalites'],
    articles: ['suivre-la-mortalite-des-pondeuses', 'poussins-et-pondeuses'],
    pages: ['suivi-production-oeufs', 'plusieurs-fermes-avicoles'],
  },
  'stock-aliment-volaille': {
    domains: ['aliment-stocks'],
    guides: ['gerer-l-aliment'],
    articles: ['consommation-aliment-pondeuses', 'indicateurs-ferme-pondeuses'],
    pages: ['cout-production-rentabilite', 'ventes-depenses-ferme-avicole'],
  },
  'ventes-depenses-ferme-avicole': {
    domains: ['depenses-ventes', 'pieces'],
    guides: ['gerer-les-ventes', 'gerer-les-depenses', 'emettre-une-piece'],
    articles: ['passer-du-cahier-au-logiciel'],
    pages: ['cout-production-rentabilite', 'plusieurs-fermes-avicoles'],
  },
  'cout-production-rentabilite': {
    domains: ['indicateurs'],
    guides: ['comprendre-les-finances'],
    articles: ['ce-que-rapporte-une-alveole', 'indicateurs-ferme-pondeuses'],
    pages: ['ventes-depenses-ferme-avicole', 'stock-aliment-volaille'],
  },
  'plusieurs-fermes-avicoles': {
    domains: [],
    guides: ['gerer-les-utilisateurs'],
    articles: ['indicateurs-ferme-pondeuses', 'passer-du-cahier-au-logiciel'],
    pages: ['gestion-cheptel-avicole', 'ventes-depenses-ferme-avicole'],
  },
};

export const FEATURE_PAGES: readonly FeaturePage[] = [
  {
    slug: 'suivi-production-oeufs',
    name: 'Suivi de la production d’œufs',
    meta: {
      title: 'Logiciel de suivi de production d’œufs et de ponte',
      description:
        'Saisissez la collecte du jour en alvéoles, œufs à l’unité et cassés. Le taux de ponte s’affiche aussitôt, par jour, mois ou année. Essai gratuit 14 jours.',
    },
    title: 'Suivre la production d’œufs, jour après jour',
    lead: 'La collecte se saisit en alvéoles depuis le poulailler, et le taux de ponte s’affiche pendant la saisie. Vous voyez une baisse le jour où elle commence.',
    problemTitle: 'Une baisse de ponte se voit souvent trop tard',
    problem: [
      'Sur un cahier, chaque ligne semble normale. C’est en additionnant le mois qu’on découvre qu’il manque des alvéoles, sans savoir quel jour la ponte a commencé à baisser.',
      'Il y a aussi les journées oubliées, celles notées deux fois, et les œufs cassés comptés un jour sur deux. Le total du mois ne correspond plus à ce qui a été vendu.',
    ],
    solutionTitle: 'Ce que Wousson enregistre et affiche',
    solution: [
      {
        title: 'Une collecte par ferme et par jour',
        body: 'Alvéoles de 30, œufs à l’unité, œufs cassés à part. Une seconde collecte le même jour est refusée : on corrige la première, et rien n’est compté deux fois.',
      },
      {
        title: 'Le taux de ponte sans calcul',
        body: 'Il s’affiche pendant la saisie, puis par jour, par mois ou par année. Seules les pondeuses comptent, jamais les poussins.',
      },
      {
        title: 'La saisie par WhatsApp',
        body: 'L’équipe envoie la collecte par message écrit ou vocal. Wousson récapitule, et rien n’est enregistré avant la confirmation.',
      },
      {
        title: 'Les journées oubliées se rattrapent',
        body: 'La date remonte aussi loin que nécessaire, tant que le mois n’est pas clôturé. Vous pouvez reprendre un ancien cahier.',
      },
      {
        title: 'Un stock d’œufs cohérent',
        body: 'Une vente qui dépasse les œufs ramassés est refusée. L’écart entre la ponte et les ventes se voit tout de suite.',
      },
      {
        title: 'Chaque saisie est signée',
        body: 'Une collecte garde le nom de celui qui l’a enregistrée, et un effacement laisse une trace.',
      },
    ],
    exampleTitle: 'Exemple : 27 alvéoles et 5 œufs',
    example: [
      'Le gestionnaire ramasse 27 alvéoles pleines et 5 œufs. Il tape 27, puis 5 : l’écran affiche 815 œufs. Il ajoute 2 cassés et enregistre.',
      'Le responsable, qui n’est pas sur place, voit la collecte arriver sur son écran Ponte sans recharger la page. Si le taux baisse trois jours de suite, il appelle la ferme le troisième jour, pas à la fin du mois.',
    ],
    faq: [
      {
        question: 'Peut-on enregistrer deux ramassages dans la journée ?',
        answer: [
          'Wousson garde une seule collecte par ferme et par jour. Si vous ramassez matin et soir, corrigez la collecte du jour avec le nouveau total.',
        ],
      },
      {
        question: 'Faut-il un ordinateur à la ferme ?',
        answer: [
          'Non. Un téléphone suffit, avec le navigateur ou WhatsApp. Il faut une connexion au moment d’enregistrer.',
        ],
      },
      {
        question: 'Les œufs cassés entrent-ils dans la production ?',
        answer: [
          'Ils se notent à part, au moment de la collecte, et se lisent séparément des œufs à vendre.',
        ],
      },
    ],
  },

  {
    slug: 'gestion-cheptel-avicole',
    name: 'Cheptel et mortalité',
    meta: {
      title: 'Gestion du cheptel avicole et suivi des mortalités',
      description:
        'Arrivages, mortalités, réformes, transferts et mises en ponte : l’effectif de poussins et de pondeuses reste juste, ferme par ferme. Essai gratuit 14 jours.',
    },
    title: 'Gérer le cheptel et suivre les mortalités',
    lead: 'Vous notez ce qui entre et ce qui sort. Wousson tient l’effectif des poussins et des pondeuses, et le taux de mortalité de chaque catégorie.',
    problemTitle: 'Combien de pondeuses avez-vous, aujourd’hui ?',
    problem: [
      'Beaucoup de fermes connaissent l’effectif du jour de l’arrivage, puis l’estiment. Quelques mortes par semaine, une vente de réforme, un transfert vers un autre site, et le chiffre du cahier n’est plus celui du poulailler.',
      'Un effectif faux fausse tout ce qui en dépend : le taux de ponte, la ration à distribuer et le nombre de poules qu’il reste à vendre en fin de ponte.',
    ],
    solutionTitle: 'Ce que Wousson enregistre et affiche',
    solution: [
      {
        title: 'Un effectif qui se tient seul',
        body: 'Personne ne le retape : il suit les arrivages, les mortalités, les réformes et les transferts que votre équipe enregistre.',
      },
      {
        title: 'Poussins et pondeuses séparés',
        body: 'Chaque mouvement précise sa catégorie. Le jour de la mise en ponte, un geste fait passer les poussins concernés en pondeuses.',
      },
      {
        title: 'La mortalité avec sa cause',
        body: 'Nombre, catégorie, date et cause présumée si vous la connaissez. Le taux du mois se lit pour chaque catégorie.',
      },
      {
        title: 'Les erreurs sont arrêtées',
        body: 'On ne peut pas déclarer plus de bêtes mortes qu’il n’y en a de présentes. L’effectif de la catégorie est rappelé avant la saisie.',
      },
      {
        title: 'Les transferts entre fermes',
        body: 'Des bêtes changent de site : l’effectif diminue d’un côté et augmente de l’autre.',
      },
      {
        title: 'La vente de réforme liée au cheptel',
        body: 'Vendre des poules de réforme les sort de l’effectif dans la même opération. Rien à noter deux fois.',
      },
    ],
    exampleTitle: 'Exemple : un mois de mouvements',
    example: [
      'Une ferme commence le mois avec 1 000 pondeuses. Elle enregistre 6 mortes, vend 40 poules de réforme et reçoit 200 pondeuses d’un autre site. L’effectif de fin de mois est de 1 154.',
      'Si le comptage au poulailler donne 1 150, l’écart de 4 bêtes se cherche dans la liste des mouvements, pas dans la mémoire de l’équipe.',
    ],
    faq: [
      {
        question: 'Wousson gère-t-il les poulets de chair ?',
        answer: [
          'Non. Wousson est fait pour les élevages de pondeuses, poussins d’élevage compris. Il ne suit ni l’engraissement ni l’abattage.',
        ],
      },
      {
        question: 'Faut-il créer des lots ou des bâtiments ?',
        answer: [
          'Non. L’effectif est tenu par ferme et par catégorie. Vous enregistrez un premier arrivage et vous pouvez commencer.',
        ],
      },
      {
        question: 'Peut-on corriger une mortalité déclarée par erreur ?',
        answer: [
          'Oui, tant que le mois est ouvert. La déclaration s’efface, l’effectif se corrige, et l’effacement reste tracé.',
        ],
      },
    ],
  },

  {
    slug: 'stock-aliment-volaille',
    name: 'Stock d’aliment',
    meta: {
      title: 'Gestion du stock d’aliment pour volaille',
      description:
        'Réceptions, sorties, pertes et seuil d’alerte : sachez combien d’aliment il reste et commandez avant la rupture. Pour élevages de pondeuses. Essai 14 jours.',
    },
    title: 'Gérer le stock d’aliment de vos pondeuses',
    lead: 'Chaque livraison entre, chaque distribution sort. Vous savez ce qu’il reste sans aller compter les sacs, et une alerte prévient avant la rupture.',
    problemTitle: 'L’aliment est la première dépense, et la moins suivie',
    problem: [
      'On découvre que l’aliment manque le jour où le dernier sac est ouvert. Il faut alors acheter en urgence, au prix du moment, ou réduire la ration. La ponte en souffre dans les deux cas.',
      'Sans trace des sorties, un sac perdu, abîmé par l’humidité ou détourné ne se remarque pas. Il passe pour de la consommation.',
    ],
    solutionTitle: 'Ce que Wousson enregistre et affiche',
    solution: [
      {
        title: 'L’achat entre en stock',
        body: 'Vous enregistrez la dépense d’aliment, avec la quantité livrée. Le stock augmente en même temps, sans seconde saisie.',
      },
      {
        title: 'Chaque sortie a un motif',
        body: 'Consommation, perte, ajustement ou transfert. Les pertes ne se cachent plus dans la consommation.',
      },
      {
        title: 'La ration sort avec la collecte',
        body: 'Si un aliment pondeuse déclare sa ration, la collecte du jour sort la quantité correspondante. Une sortie déjà saisie n’est pas comptée deux fois.',
      },
      {
        title: 'Un seuil d’alerte par article',
        body: 'Quand le stock passe en dessous, l’application vous prévient. Vous commandez à temps.',
      },
      {
        title: 'Jamais de stock négatif',
        body: 'Le stock s’affiche avant la saisie, et une sortie qui le dépasse est refusée.',
      },
      {
        title: 'Des bons d’entrée et de sortie',
        body: 'Ils se numérotent automatiquement et s’impriment en PDF depuis le mouvement.',
      },
    ],
    exampleTitle: 'Exemple : fixer le bon seuil d’alerte',
    example: [
      'Une ferme de 1 000 pondeuses distribue 115 g par poule, soit 115 kg par jour. Son fournisseur livre en 5 jours, et elle veut garder 3 jours d’avance.',
      'Il lui faut 8 jours de stock au moment de commander, donc 920 kg. C’est le seuil à donner à l’article. Dès que le stock descend sous 920 kg, l’alerte apparaît.',
    ],
    faq: [
      {
        question: 'Peut-on suivre autre chose que l’aliment ?',
        answer: [
          'Oui. Les autres articles de la ferme se suivent de la même façon, avec leurs entrées, leurs sorties et leur seuil.',
        ],
      },
      {
        question: 'Comment corriger une erreur de stock ?',
        answer: [
          'Le mouvement d’origine ne disparaît pas : vous enregistrez une correction, en hausse ou en baisse, et les deux traces restent.',
        ],
      },
      {
        question: 'Wousson formule-t-il les rations ?',
        answer: [
          'Non. Wousson suit l’aliment que vous achetez et distribuez. La composition de la ration reste l’affaire de votre fournisseur ou de votre technicien.',
        ],
      },
    ],
  },

  {
    slug: 'ventes-depenses-ferme-avicole',
    name: 'Ventes, dépenses et factures',
    meta: {
      title: 'Ventes, dépenses et factures d’une ferme avicole',
      description:
        'Ventes d’œufs, dépenses avec photo du reçu, créances clients, factures et bons en PDF : l’argent de la ferme au même endroit. Essai gratuit 14 jours.',
    },
    title: 'Tenir les ventes, les dépenses et les factures de la ferme',
    lead: 'Ce qui est vendu, ce qui est payé, ce que chaque client doit encore. Les factures et les reçus sortent de la même saisie.',
    problemTitle: 'L’argent circule, les traces se perdent',
    problem: [
      'Des reçus dans une poche, une vente à crédit notée au dos du cahier, un acompte dont on ne sait plus s’il a été déduit. À la fin du mois, on connaît l’argent en caisse, pas celui qui reste à encaisser.',
      'Le jour où un comptable, un associé ou une banque demande des chiffres, il faut tout reconstituer.',
    ],
    solutionTitle: 'Ce que Wousson enregistre et affiche',
    solution: [
      {
        title: 'Une vente en quelques gestes',
        body: 'Produit, quantité, prix. Deux montants suffisent, le troisième se déduit, et le dernier prix pratiqué avec ce client est proposé.',
      },
      {
        title: 'Les créances, client par client',
        body: 'Un paiement partiel est accepté. Ce qui reste dû se retrouve sur la fiche du client, avec ses achats.',
      },
      {
        title: 'La relance déjà rédigée',
        body: 'Wousson prépare un message WhatsApp ou SMS avec les ventes impayées et le total. Vous l’envoyez depuis votre propre numéro.',
      },
      {
        title: 'Les dépenses avec leur reçu',
        body: 'Photographiez le justificatif en saisissant. Un filtre montre les dépenses auxquelles il en manque un.',
      },
      {
        title: 'Factures, reçus et bons en PDF',
        body: 'Quatre pièces, numérotées automatiquement, imprimées depuis l’écriture qui existe déjà. Rien n’est à ressaisir.',
      },
      {
        title: 'Des exports pour le comptable',
        body: 'Les écritures d’un mois ou d’une année en fichier CSV, le bilan du mois et le relevé d’un client en PDF.',
      },
    ],
    exampleTitle: 'Exemple : une vente à moitié payée',
    example: [
      'Un client prend 50 alvéoles et règle la moitié. Le gestionnaire enregistre la vente, puis l’encaissement. La facture sort en PDF, le reçu aussi, et la moitié restante devient une créance au nom du client.',
      'Deux semaines plus tard, le responsable ouvre la fiche, touche « Relancer », et le message part avec la date, le montant et le total dû.',
    ],
    faq: [
      {
        question: 'Wousson remplace-t-il un logiciel de comptabilité ?',
        answer: [
          'Non. Il tient les ventes, les dépenses et les créances de la ferme, et les exporte. Les déclarations fiscales et les comptes annuels restent du ressort de votre comptable.',
        ],
      },
      {
        question: 'Dans quelle devise peut-on tenir ses comptes ?',
        answer: [
          'Franc guinéen (GNF), franc CFA (XOF ou XAF), euro ou dollar. La devise se choisit au départ, avant le premier montant.',
        ],
      },
      {
        question: 'Qui peut voir l’argent de la ferme ?',
        answer: [
          'Le responsable voit tout. Un gestionnaire voit les ventes ou les dépenses seulement si le responsable lui a attribué ce travail.',
        ],
      },
    ],
  },

  {
    slug: 'cout-production-rentabilite',
    name: 'Coût par alvéole et rentabilité',
    meta: {
      title: 'Coût de production des œufs et rentabilité',
      description:
        'Combien coûte une alvéole, combien rapporte la ferme ? Wousson affiche le coût par alvéole et la marge nette, par jour, mois ou année. Essai 14 jours.',
    },
    title: 'Connaître le coût d’une alvéole et la rentabilité de la ferme',
    lead: 'Le coût de production par alvéole et la marge nette se lisent en moins de trois clics, à partir de ce que l’équipe enregistre chaque jour.',
    problemTitle: 'Vendre beaucoup ne veut pas dire gagner de l’argent',
    problem: [
      'Le prix de vente d’une alvéole est connu de tous. Son coût, presque jamais. Tant qu’il reste une impression, il est impossible de dire si une remise accordée à un gros client laisse encore un bénéfice.',
      'Le calcul à la main demande de réunir l’aliment, les salaires, l’énergie, les soins et la production du même mois. Il se fait une fois, puis on l’abandonne.',
    ],
    solutionTitle: 'Ce que Wousson affiche',
    solution: [
      {
        title: 'Le coût d’une alvéole',
        body: 'Il se lit pour un jour, un mois ou une année, et suit les dépenses et la production enregistrées.',
      },
      {
        title: 'La marge nette',
        body: 'Vous voyez les mois où elle progresse et ceux où elle recule.',
      },
      {
        title: 'Le détail derrière chaque chiffre',
        body: 'Toucher un montant ouvre ce qui le compose. Vous savez quelle dépense a pesé.',
      },
      {
        title: 'L’élevage des poussins à part',
        body: 'Le coût des poussins qui ne pondent pas encore se lit à côté, sans gonfler celui de l’alvéole.',
      },
      {
        title: 'Un mois clôturé ne bouge plus',
        body: 'Une fois le mois vérifié et clôturé, ses chiffres sont figés. Vous pouvez les présenter à un associé ou à une banque.',
      },
      {
        title: 'Le bilan du mois en PDF',
        body: 'Le responsable l’exporte pour l’imprimer ou l’envoyer.',
      },
    ],
    exampleTitle: 'Exemple : accorder ou non une remise',
    example: [
      'Un revendeur demande 5 % de moins contre une commande régulière. L’alvéole se vend 2 300 francs et l’écran indique un coût de 2 000 francs sur le mois. Avec la remise, elle partirait à 2 185 francs : il resterait 185 francs par alvéole au lieu de 300.',
      'La réponse dépend de vous, mais elle se prend avec deux chiffres sous les yeux. Ces montants sont inventés pour l’exemple.',
    ],
    faq: [
      {
        question: 'Que faut-il saisir pour obtenir un coût fiable ?',
        answer: [
          'Les collectes, les sorties d’aliment avec leur prix d’achat, et les autres dépenses de la ferme. S’il manque une information, Wousson l’indique au lieu d’afficher un chiffre faux.',
        ],
      },
      {
        question: 'Peut-on comparer plusieurs mois ?',
        answer: [
          'Oui. Les périodes se suivent à l’écran, et un mois sans saisie reste visible au lieu de disparaître.',
        ],
      },
      {
        question: 'Wousson garantit-il une meilleure rentabilité ?',
        answer: [
          'Non, aucun logiciel ne le peut. Il montre ce que coûte et ce que rapporte la ferme ; les décisions restent les vôtres.',
        ],
      },
    ],
  },

  {
    slug: 'plusieurs-fermes-avicoles',
    name: 'Plusieurs fermes et équipes',
    meta: {
      title: 'Logiciel pour gérer plusieurs fermes avicoles',
      description:
        'Suivez toutes vos fermes de pondeuses depuis un compte : effectif, ponte, stocks et argent de chaque site, droits par personne. Essai gratuit 14 jours.',
    },
    title: 'Gérer plusieurs fermes avicoles depuis un seul compte',
    lead: 'Chaque site garde son cheptel, sa ponte, ses stocks et ses comptes. Vous passez de l’un à l’autre sans vous déplacer, au même prix quel que soit leur nombre.',
    problemTitle: 'Une ferme de plus, des appels de plus',
    problem: [
      'Avec deux ou trois sites, le propriétaire passe sa soirée au téléphone à demander les chiffres du jour. Chacun les donne à sa façon, et il les recopie.',
      'Le jour où un gestionnaire s’en va, son cahier part parfois avec lui.',
    ],
    solutionTitle: 'Ce que Wousson permet',
    solution: [
      {
        title: 'Autant de fermes que nécessaire',
        body: 'Le responsable ouvre une ferme en lui donnant un nom, puis enregistre son effectif de départ. L’abonnement ne change pas.',
      },
      {
        title: 'Chaque gestionnaire dans sa ferme',
        body: 'Il ne voit et ne saisit que ce qui concerne son site. Le responsable voit toute l’organisation.',
      },
      {
        title: 'Des droits par type de travail',
        body: 'Collecte et cheptel, aliment et stocks, ventes, dépenses : vous attribuez à chacun ce qui lui revient.',
      },
      {
        title: 'L’argent reste confidentiel',
        body: 'Un membre qui s’occupe de la collecte ne lit ni les ventes, ni les dépenses, ni les marges.',
      },
      {
        title: 'Les transferts d’un site à l’autre',
        body: 'Des bêtes quittent une ferme et entrent dans l’autre. Les deux effectifs restent justes.',
      },
      {
        title: 'L’historique reste à l’entreprise',
        body: 'Quand quelqu’un part, son accès s’arrête aussitôt. Ses saisies restent, avec son nom.',
      },
    ],
    exampleTitle: 'Exemple : deux sites, trois personnes',
    example: [
      'Un propriétaire a deux fermes, un gestionnaire sur chacune et une personne qui s’occupe des ventes. Les gestionnaires reçoivent la collecte, le cheptel et les stocks de leur site. La troisième personne reçoit les ventes.',
      'Le propriétaire ouvre la première ferme, lit la ponte et la marge du mois, puis passe à la seconde. Il n’a appelé personne.',
    ],
    faq: [
      {
        question: 'Le prix augmente-t-il avec le nombre de fermes ?',
        answer: [
          'Non. L’abonnement mensuel couvre autant de fermes et de membres que nécessaire.',
        ],
      },
      {
        question: 'Que devient une ferme qui s’arrête ?',
        answer: [
          'Elle se ferme sans se supprimer : elle quitte le travail quotidien, garde son historique lisible, et peut être rouverte.',
        ],
      },
      {
        question: 'Une autre entreprise peut-elle voir mes chiffres ?',
        answer: [
          'Non. Chaque organisation ne voit que ses propres fermes, et l’équipe Wousson n’a pas accès à vos collectes, à vos ventes ni à vos marges.',
        ],
      },
    ],
  },
];
