/**
 * Les textes des pages et de leur cadre : en-tête, pied de page, 404.
 *
 * Le contenu métier (fonctionnalités, guide, aide, légal) a ses propres
 * fichiers ; ceux-ci portent ce que les pages disaient en dur. Le français
 * est le modèle, `en/pages.ts` le suit clé pour clé (ADR-022).
 */

type Titled = { readonly title: string; readonly body: string };
type Question = {
  readonly question: string;
  readonly answer: readonly string[];
};
type Meta = { readonly title: string; readonly description: string };

export type PageTexts = {
  readonly chrome: {
    readonly skipLink: string;
    readonly mainNav: string;
    readonly mainNavMobile: string;
    readonly menu: string;
    readonly signIn: string;
    readonly tryWousson: string;
    readonly footerTagline: string;
    readonly footerWhatsapp: string;
    readonly publishedBy: string;
    readonly breadcrumb: string;
    /** Devant le parcours du guide qui apprend le geste. */
    readonly inGuide: string;
    readonly pending: string;
    /** Le nom de la langue, écrit dans cette langue. */
    readonly languageName: string;
    readonly languageSwitch: string;
    readonly siteTitle: string;
    readonly ogLocale: string;
    /** Le bouton d’essai de l’accueil. */
    readonly ctaTry: (days: number) => string;
  };
  readonly home: {
    readonly meta: Meta;
    readonly heroTitle: string;
    readonly heroLead: string;
    readonly seeFeatures: string;
    readonly problemTitle: string;
    readonly problemLead: string;
    readonly problems: readonly Titled[];
    readonly solutionTitle: string;
    readonly solutionLead: string;
    /**
     * Un bénéfice par domaine. `slug` renvoie à `features.ts`, qui donne le
     * nom : un domaine inconnu arrête la construction.
     */
    readonly domains: readonly { slug: string; body: string }[];
    readonly resultsTitle: string;
    readonly results: readonly Titled[];
    readonly faqTitle: string;
    /** `price` est déjà écrit dans la langue : « 22 € », « €22 ». */
    readonly faq: (price: string, trialDays: number) => readonly Question[];
    readonly seePricing: string;
    readonly ctaTitle: string;
    readonly ctaBody: (trialDays: number) => string;
    readonly ctaWhatsapp: string;
  };
  readonly features: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    /** Sous les six domaines : la page qui n’appartient à aucun d’eux. */
    readonly moreTitle: string;
    readonly moreLead: string;
    readonly moreLink: string;
  };
  /** Le cadre des pages de fonctionnalité ; leur texte est ailleurs. */
  readonly featurePage: {
    readonly breadcrumb: string;
    readonly faqTitle: string;
    readonly goFurther: string;
    readonly inBlog: string;
    readonly alsoSee: string;
    readonly ctaTitle: string;
    readonly notFound: string;
  };
  readonly about: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly whoTitle: string;
    /** Le premier paragraphe reçoit le nom de l’éditeur. */
    readonly who: (publisher: string) => readonly string[];
    readonly promiseTitle: string;
    readonly promises: readonly Titled[];
  };
  readonly contact: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly whatsappTitle: string;
    readonly whatsappBody: string;
    readonly emailTitle: string;
    readonly emailBody: string;
    readonly usersTitle: string;
    readonly usersBody: string;
  };
  /** La page que Paddle ouvre pour une transaction : elle n’est pas indexée. */
  readonly pay: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly loading: string;
    readonly missingTitle: string;
    readonly missingBody: string;
    readonly unavailableTitle: string;
    readonly unavailableBody: string;
    readonly doneTitle: string;
    readonly doneBody: string;
    readonly openApp: string;
  };
  readonly pricing: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly monthlyName: string;
    readonly perMonth: string;
    readonly monthlyNote: string;
    readonly vatNote: string;
    readonly includedTitle: string;
    readonly included: readonly string[];
    readonly trialTitle: string;
    readonly trialBody: (days: number) => string;
    readonly paymentTitle: string;
    readonly paymentBody: string;
    readonly endTitle: string;
    readonly endBody: string;
    readonly refundText: string;
    readonly refundLink: string;
    readonly termsLink: string;
    readonly cta: string;
    readonly seeFeatures: string;
    readonly faqTitle: string;
    readonly faq: readonly Question[];
    readonly helpLink: string;
  };
  readonly guide: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly audiences: Readonly<
      Record<'manager' | 'lead', { label: string; intro: string }>
    >;
    readonly steps: (n: number) => string;
    readonly neighbours: string;
    readonly previous: string;
    readonly next: string;
    /** Devant la rubrique du centre d’aide liée au parcours. */
    readonly ifStuck: string;
    readonly allJourneys: string;
    readonly notFound: string;
  };
  readonly help: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: (n: number) => string;
    readonly answers: (n: number) => string;
    readonly notFoundTitle: string;
    readonly notFoundLead: string;
    readonly allCategories: string;
    readonly notFound: string;
  };
  readonly blog: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    /** Pour `Intl.DateTimeFormat` : la date à la façon de la langue. */
    readonly dateLocale: string;
    readonly published: (date: string) => string;
    readonly updated: (date: string) => string;
    readonly sources: string;
    readonly nextReads: string;
    readonly notFound: string;
  };
  readonly legal: {
    readonly updated: string;
    readonly dateLocale: string;
    readonly others: string;
    /** Dit en tête d’un document traduit ; vide pour l’original. */
    readonly translationNotice: string;
    readonly notFound: string;
  };
  readonly notFound: {
    readonly title: string;
    readonly lead: string;
    readonly home: string;
  };
};

export const PAGES: PageTexts = {
  chrome: {
    skipLink: 'Aller au contenu',
    mainNav: 'Navigation principale',
    mainNavMobile: 'Navigation principale, mobile',
    menu: 'Menu',
    signIn: 'Se connecter',
    tryWousson: 'Essayer Wousson',
    footerTagline: 'Le logiciel de gestion des élevages de poules pondeuses.',
    footerWhatsapp: 'Nous écrire sur WhatsApp',
    publishedBy: 'édité par',
    breadcrumb: 'Fil d’Ariane',
    inGuide: 'Dans le guide',
    pending: 'À renseigner',
    languageName: 'Français',
    languageSwitch: 'Langue',
    siteTitle: 'Logiciel de gestion pour élevage de poules pondeuses | Wousson',
    ogLocale: 'fr_FR',
    ctaTry: (days) => `Essayer ${days} jours`,
  },

  home: {
    meta: {
      title: 'Logiciel de gestion pour élevage de poules pondeuses | Wousson',
      description:
        'Logiciel de gestion avicole pour poules pondeuses : cheptel, ' +
        'collectes d’œufs, stocks, ventes, dépenses et rentabilité de vos ' +
        'fermes. Essai gratuit 14 jours.',
    },
    heroTitle: 'Le logiciel de gestion des élevages de poules pondeuses',
    heroLead:
      'Pilotez votre ferme avicole et maîtrisez enfin vos chiffres. Votre ' +
      'équipe note la ponte, le cheptel, l’aliment, les ventes et les ' +
      'dépenses sur le terrain. Vous voyez ce que chaque ferme produit et ' +
      'rapporte.',
    seeFeatures: 'Voir les fonctionnalités',
    problemTitle: 'La ferme tourne, ses chiffres beaucoup moins',
    problemLead:
      'Le travail est fait chaque jour. C’est sa trace qui se perd en route.',
    problems: [
      {
        title: 'Des stocks mal suivis',
        body:
          'On découvre que l’aliment manque le jour où le dernier sac est ' +
          'ouvert.',
      },
      {
        title: 'Des collectes oubliées',
        body:
          'Une journée notée sur un bout de papier, puis perdue. Le mois ne ' +
          'tombe plus juste.',
      },
      {
        title: 'Des dépenses dispersées',
        body:
          'Des reçus dans une poche, des achats de mémoire, rien au même ' +
          'endroit.',
      },
      {
        title: 'Une rentabilité difficile à calculer',
        body:
          'À la fin du mois, personne ne sait dire ce qu’a coûté une alvéole ' +
          'ni ce que la ferme a rapporté.',
      },
    ],
    solutionTitle: 'Six domaines, de la collecte à la marge',
    solutionLead:
      'Wousson reprend les gestes que la ferme fait déjà, et en tire le ' +
      'reste.',
    domains: [
      {
        slug: 'cheptel',
        body:
          'Arrivages, mortalités, réformes et mises en ponte se notent au ' +
          'jour le jour. L’effectif des poussins et des pondeuses suit.',
      },
      {
        slug: 'production',
        body:
          'La collecte du jour se saisit en alvéoles et en œufs à l’unité, ' +
          'avec les œufs cassés.',
      },
      {
        slug: 'aliment-stocks',
        body:
          'Chaque réception et chaque sortie d’aliment s’enregistre. Le stock ' +
          'restant s’affiche avant la saisie.',
      },
      {
        slug: 'depenses-ventes',
        body:
          'Ventes et dépenses saisies le jour où elles ont lieu, et ce qui ' +
          'reste à encaisser, client par client.',
      },
      {
        slug: 'pieces',
        body:
          'Facture, reçu, bon d’entrée et bon de sortie, numérotés et ' +
          'imprimés depuis l’opération qui les produit.',
      },
      {
        slug: 'indicateurs',
        body:
          'Le coût d’une alvéole et la marge nette, pour le jour, le mois ou ' +
          'l’année, en moins de trois clics.',
      },
    ],
    resultsTitle: 'Ce que vous y gagnez',
    results: [
      {
        title: 'Un historique fiable',
        body:
          'Comparez une journée, un mois ou une année à la précédente, sur ' +
          'des chiffres que personne n’a recopiés.',
      },
      {
        title: 'Des achats anticipés',
        body:
          'Une alerte prévient quand un stock passe sous son seuil : vous ' +
          'commandez avant la rupture.',
      },
      {
        title: 'Des décisions éclairées',
        body:
          'Repérez les mois où la marge progresse ou recule, et ce qui l’a ' +
          'fait bouger.',
      },
      {
        title: 'Plusieurs fermes, sans se déplacer',
        body:
          'Chaque membre de l’équipe saisit ce qui lui revient. Vous suivez ' +
          'toutes vos fermes sans les appeler une à une.',
      },
    ],
    faqTitle: 'Avant de commencer',
    faq: (price, days) => [
      {
        question: 'Combien coûte Wousson ?',
        answer: [
          `${price} HT par mois, avec toutes les fonctionnalités et autant de fermes et de membres que nécessaire. L’essai dure ${days} jours, sans carte bancaire.`,
        ],
      },
      {
        question: 'Est-ce fait pour les poulets de chair ?',
        answer: [
          'Non. Wousson est fait pour les élevages de poules pondeuses, poussins d’élevage compris. Il ne gère ni l’engraissement, ni le couvoir, ni l’abattage.',
        ],
      },
      {
        question: 'Faut-il installer quelque chose ?',
        answer: [
          'Non. Wousson s’ouvre dans le navigateur d’un téléphone, d’une tablette ou d’un ordinateur. L’équipe peut aussi saisir par WhatsApp.',
        ],
      },
      {
        question: 'Wousson fonctionne-t-il sans connexion ?',
        answer: [
          'Il faut du réseau pour enregistrer et pour lire les chiffres. Une journée manquée se rattrape dès que la connexion revient, à sa vraie date.',
        ],
      },
      {
        question: 'Que deviennent mes données si j’arrête ?',
        answer: [
          'Elles restent consultables. Seule la saisie s’arrête, jusqu’au prochain paiement.',
        ],
      },
    ],
    seePricing: 'Voir le tarif',
    ctaTitle: 'Prêt à voir clair dans vos chiffres ?',
    ctaBody: (trialDays) =>
      `Posez-nous vos questions sur WhatsApp, ou essayez Wousson ` +
      `${trialDays} jours sans carte bancaire.`,
    ctaWhatsapp: 'Nous contacter sur WhatsApp',
  },

  features: {
    meta: {
      title: 'Fonctionnalités du logiciel de gestion avicole',
      description:
        'Cheptel, production d’œufs, stock d’aliment, ventes, dépenses, ' +
        'factures, coût par alvéole et marges : tout ce que Wousson suit dans ' +
        'un élevage de pondeuses.',
    },
    title: 'Les fonctionnalités de Wousson',
    moreTitle: 'Plusieurs fermes, plusieurs personnes',
    moreLead:
      'Ouvrez autant de fermes que nécessaire et donnez à chacun le travail ' +
      'qui lui revient, sans changer d’abonnement.',
    moreLink: 'Gérer plusieurs fermes',
    lead:
      'Six domaines, dans l’ordre de la journée d’une ferme : le cheptel ' +
      'd’abord, ce qu’il produit, ce qu’il consomme, puis l’argent.',
  },

  featurePage: {
    breadcrumb: 'Fonctionnalités',
    faqTitle: 'Questions fréquentes',
    goFurther: 'Pour aller plus loin',
    inBlog: 'Dans le blog',
    alsoSee: 'Voir aussi',
    ctaTitle: 'Essayez avec les chiffres de votre ferme',
    notFound: 'Page introuvable',
  },

  about: {
    meta: {
      title: 'À propos',
      description:
        'Pourquoi Wousson existe, ce que nous garantissons, et comment ' +
        'nous joindre.',
    },
    title: 'À propos de Wousson',
    lead:
      'Wousson existe pour qu’un éleveur de pondeuses sache, chaque jour, ' +
      'ce que sa ferme produit et ce qu’elle lui rapporte.',
    whoTitle: 'Qui sommes-nous',
    who: (publisher) => [
      `Wousson est conçu et édité par ${publisher}.`,
      'Nous travaillons au contact des éleveurs. Wousson sert chaque jour ' +
        'dans une ferme de pondeuses en activité, et c’est de là que ' +
        'viennent la plupart de ses évolutions.',
      'Nous ne vendons pas un logiciel généraliste repeint aux couleurs de ' +
        'la volaille. Nous construisons un outil pour un seul métier.',
    ],
    promiseTitle: 'Ce que nous garantissons',
    promises: [
      {
        title: 'Vos données restent les vôtres',
        body:
          'Ce que vous saisissez sert à votre ferme, et à rien d’autre. ' +
          'Chaque organisation ne voit que ses propres fermes, et l’équipe ' +
          'Wousson n’a pas accès à vos collectes, à vos ventes ni à vos ' +
          'marges.',
      },
      {
        title: 'Un chiffre juste, ou pas de chiffre',
        body:
          'Wousson refuse une saisie incohérente plutôt que de l’accepter en ' +
          'silence. Les chiffres se refont à partir de ce que votre équipe a ' +
          'saisi : personne ne les retape.',
      },
      {
        title: 'Simple d’abord',
        body:
          'Un écran de trop est un écran que personne n’ouvre. Chaque ' +
          'saisie tient en quelques gestes.',
      },
      {
        title: 'Vos données restent consultables',
        body:
          'Si l’abonnement s’arrête, seule la saisie s’arrête. Tout ce que ' +
          'vous avez enregistré reste lisible.',
      },
    ],
  },

  contact: {
    meta: {
      title: 'Contact',
      description:
        'Une question avant de commencer, un blocage, un règlement : ' +
        'écrivez à l’équipe Wousson sur WhatsApp ou par courriel.',
    },
    title: 'Nous contacter',
    lead: 'Une personne de l’équipe vous répond.',
    whatsappTitle: 'WhatsApp',
    whatsappBody: 'Le plus rapide pour une question.',
    emailTitle: 'Courriel',
    emailBody: 'Pour un document ou une demande écrite.',
    usersTitle: 'Vous utilisez déjà Wousson',
    usersBody: 'Les réponses aux blocages les plus courants.',
  },

  pay: {
    meta: {
      title: 'Paiement de l’abonnement',
      description: 'Page de paiement sécurisée de l’abonnement Wousson.',
    },
    title: 'Paiement de l’abonnement',
    lead: 'La page de paiement sécurisée s’ouvre ici. Vous n’avez rien à saisir sur cette page elle-même.',
    loading: 'Ouverture de la page de paiement en cours.',
    missingTitle: 'Aucun paiement à ouvrir',
    missingBody:
      'Ce lien ne désigne aucun paiement. Retournez dans l’application et choisissez votre formule depuis l’écran Abonnement.',
    unavailableTitle: 'La page de paiement n’a pas pu s’ouvrir',
    unavailableBody:
      'Vérifiez votre connexion et désactivez un éventuel bloqueur de publicités, puis rechargez cette page. Aucun paiement n’est confirmé depuis cette page.',
    doneTitle: 'Retour dans l’application',
    doneBody:
      'Cette page ne confirme rien. Rouvrez l’application : l’état de votre abonnement y est lu sur nos serveurs, et la confirmation peut prendre quelques instants.',
    openApp: 'Ouvrir l’application',
  },

  pricing: {
    meta: {
      title: 'Tarif du logiciel de gestion avicole, 22 € HT par mois',
      description:
        'Un seul abonnement mensuel à 22 € HT, toutes fonctionnalités et ' +
        'toutes vos fermes comprises. 14 jours d’essai gratuit sans carte ' +
        'bancaire.',
    },
    title: 'Un seul tarif, toutes vos fermes comprises',
    lead:
      'Un logiciel en ligne pour gérer votre élevage de poules pondeuses. ' +
      'Un seul abonnement, mensuel, avec toutes les fonctionnalités.',
    monthlyName: 'Mensuel',
    perMonth: 'HT par mois',
    monthlyNote: 'Soit 26,40 € TTC par mois pour un client en France.',
    vatNote:
      'La TVA applicable est calculée selon le pays du client au moment du ' +
      'paiement.',
    includedTitle: 'Ce que comprend l’abonnement',
    included: [
      'La saisie de la ponte, chaque jour',
      'Le stock et la consommation d’aliment',
      'Les dépenses et les ventes',
      'Les marges et le coût de production',
      'Autant de fermes et de membres que nécessaire',
      'La saisie par WhatsApp',
      'L’export en PDF',
      'Le téléphone, la tablette et l’ordinateur',
    ],
    trialTitle: 'Quatorze jours d’essai',
    trialBody: (days) =>
      `${days} jours d’essai gratuit, sans carte bancaire, pour saisir vos ` +
      'collectes et voir vos premiers indicateurs. Sans engagement. S’abonner ' +
      'pendant l’essai ne vous fait perdre aucun jour.',
    paymentTitle: 'Paiement sécurisé par Paddle',
    paymentBody:
      'Le paiement par carte est traité par Paddle, revendeur officiel de ' +
      'Wousson, qui émet la facture et applique la TVA. L’abonnement se ' +
      'renouvelle automatiquement et se résilie à tout moment depuis ' +
      'l’espace client.',
    endTitle: 'Sans abonnement',
    endBody:
      'Vos données restent consultables. Seule la saisie s’arrête, jusqu’au ' +
      'paiement.',
    refundText: 'Remboursement possible dans les quatorze jours :',
    refundLink: 'politique de remboursement',
    termsLink: 'conditions générales',
    cta: 'Commencer l’essai',
    seeFeatures: 'Voir les fonctionnalités',
    faqTitle: 'Questions sur l’abonnement',
    faq: [
      {
        question: 'Le prix change-t-il avec le nombre de fermes ou de poules ?',
        answer: [
          'Non. Le même abonnement couvre toutes vos fermes, tout votre cheptel et toute votre équipe.',
        ],
      },
      {
        question: 'Que se passe-t-il à la fin de l’essai ?',
        answer: [
          'Rien n’est prélevé, puisqu’aucune carte n’est demandée. Vos données restent consultables et la saisie s’arrête. Elle reprend si vous vous abonnez.',
        ],
      },
      {
        question: 'Comment résilier ?',
        answer: [
          'Depuis l’espace client, à tout moment. La résiliation prend effet à la fin de la période déjà payée.',
        ],
      },
      {
        question: 'Comment payer ?',
        answer: [
          'Par carte bancaire, en ligne. Paddle, revendeur officiel de Wousson, encaisse le paiement et vous envoie la facture.',
        ],
      },
      {
        question: 'Puis-je tenir ma ferme dans une autre monnaie que l’euro ?',
        answer: [
          'Oui : franc guinéen, franc CFA (XOF ou XAF), euro ou dollar. Seul l’abonnement se paie en euros.',
        ],
      },
    ],
    helpLink: 'Toutes les réponses sur l’abonnement',
  },

  guide: {
    meta: {
      title: 'Guide d’utilisation',
      description:
        'Les parcours de Wousson, étape par étape : démarrer, saisir la ' +
        'collecte, suivre les stocks, lire les indicateurs.',
    },
    title: 'Guide d’utilisation',
    lead: 'Dix parcours, chacun mené du premier écran au résultat.',
    audiences: {
      manager: {
        label: 'Gestionnaire',
        intro:
          'La journée d’une ferme : collecte, mortalités, stocks, ventes et ' +
          'dépenses.',
      },
      lead: {
        label: 'Responsable',
        intro: 'Le pilotage de l’organisation et de ses fermes.',
      },
    },
    steps: (n) => `${n} étapes`,
    neighbours: 'Suite du parcours',
    previous: 'Précédent',
    next: 'Suivant',
    ifStuck: 'En cas de blocage',
    allJourneys: 'Tous les parcours',
    notFound: 'Parcours introuvable',
  },

  help: {
    meta: {
      title: 'Centre d’aide',
      description:
        'Réponses aux questions qui reviennent : connexion, cheptel, ' +
        'collecte, stocks, finances, utilisateurs.',
    },
    title: 'Centre d’aide',
    lead: (n) => `${n} réponses, classées par situation.`,
    answers: (n) => `${n} réponse${n > 1 ? 's' : ''}`,
    notFoundTitle: 'Vous ne trouvez pas votre réponse ?',
    notFoundLead:
      'Le guide d’utilisation décrit les parcours complets, étape par ' +
      'étape. Pour le reste, écrivez-nous sur WhatsApp.',
    allCategories: 'Toutes les rubriques',
    notFound: 'Rubrique introuvable',
  },

  blog: {
    meta: {
      title: 'Blog : gérer un élevage de poules pondeuses',
      description:
        'Calculer le taux de ponte, la ration, la mortalité et le coût d’une ' +
        'alvéole : méthodes et exemples pour les éleveurs de pondeuses.',
    },
    title: 'Le blog des éleveurs de pondeuses',
    lead: 'Taux de ponte, aliment, mortalité, coût d’une alvéole : des méthodes à appliquer sur votre ferme, avec ou sans logiciel.',
    dateLocale: 'fr-FR',
    published: (date) => `Publié le ${date}`,
    updated: (date) => `mis à jour le ${date}`,
    sources: 'Sources',
    nextReads: 'À lire ensuite',
    notFound: 'Article introuvable',
  },

  legal: {
    updated: 'Dernière mise à jour :',
    dateLocale: 'fr-FR',
    others: 'Autres documents',
    translationNotice: '',
    notFound: 'Document introuvable',
  },

  notFound: {
    title: 'Cette page n’existe pas',
    lead:
      'L’adresse demandée est introuvable. Elle a peut-être changé, ou le ' +
      'lien qui vous a mené ici est ancien.',
    home: 'Accueil',
  },
};
