/**
 * Le blog : des articles pour les éleveurs de pondeuses.
 *
 * D’ABORD UTILE SANS WOUSSON. Un article répond en entier à la question de
 * son titre ; le produit n’y paraît que là où il sert, et le lien vers sa
 * page est en bas.
 *
 * UNE FORMULE DU MÉTIER SE PUBLIE, AVEC SA SOURCE ; la façon dont Wousson
 * calcule, non (ADR-066). Un exemple chiffré se dit exemple.
 *
 * Même architecture que le centre d’aide : des données typées, versionnées.
 * Publier un article, c’est ajouter un objet, dans les deux langues, avec
 * le même slug, et son icône.
 */

export type BlogSection = {
  readonly title?: string;
  readonly body: readonly string[];
  /** Après le texte : des points parallèles. */
  readonly list?: readonly string[];
  /** Après le texte : un tableau, qui défile sur un petit écran. */
  readonly table?: {
    readonly head: readonly string[];
    readonly rows: readonly (readonly string[])[];
  };
  /** Une page du site qui prolonge la section. Chemin français. */
  readonly link?: { readonly href: string; readonly label: string };
};

export type BlogArticle = {
  readonly slug: string;
  readonly title: string;
  /** Le titre pour les moteurs, quand celui de la page est trop long. */
  readonly metaTitle?: string;
  /** Une phrase, sur la carte et en chapeau de l’article. */
  readonly summary: string;
  /** Date de publication, AAAA-MM-JJ. */
  readonly published: string;
  /** Date de la dernière reprise du texte. */
  readonly updated?: string;
  /** La page de fonctionnalité liée au sujet. */
  readonly feature: string;
  readonly sections: readonly BlogSection[];
  readonly sources?: readonly {
    readonly label: string;
    readonly href: string;
  }[];
};

const GUIDE_PF = {
  label:
    'Guide d’élevage des poules pondeuses en petite exploitation, sur le site de la Direction de l’agriculture de Polynésie française',
  href: 'https://www.service-public.pf/dag/wp-content/uploads/sites/28/2024/09/DAG-BAT3.pdf',
} as const;
const AVIFORUM = {
  label:
    'Planifier et évaluer la production, manuel de formation avicole publié sur le site d’Aviforum (Suisse)',
  href: 'https://www.aviforum.ch/fr/Portaldata/1/Resources/wissen/lehrmittel/6_Planen_f_low.pdf',
} as const;
const SAPA = {
  label:
    'Commercial Layers, module de formation de la South African Poultry Association, 2013 (en anglais)',
  href: 'https://sapoultry.co.za/pdf-training/commercial-layers.pdf',
} as const;

/** Du plus récent au plus ancien. */
export const BLOG_ARTICLES: readonly BlogArticle[] = [
  {
    slug: 'calculer-le-taux-de-ponte',
    title: 'Comment calculer le taux de ponte de ses poules pondeuses',
    metaTitle: 'Taux de ponte : formule, exemple et repères',
    summary:
      'La formule du jour, celle du mois, un exemple chiffré et les erreurs qui faussent le résultat.',
    published: '2026-12-22',
    updated: '2026-12-23',
    feature: 'suivi-production-oeufs',
    sections: [
      {
        body: [
          'Le taux de ponte dit combien d’œufs pondent 100 poules en une journée. On divise les œufs ramassés par les poules présentes, puis on multiplie par 100.',
          'Exemple : 950 poules présentes et 812 œufs ramassés donnent 812 ÷ 950 × 100, soit 85,5 %.',
        ],
      },
      {
        title: 'Sur une semaine ou un mois',
        body: [
          'Il ne faut pas faire la moyenne des taux de chaque jour. On additionne les œufs de la période, on additionne les poules présentes chaque jour, puis on divise le premier total par le second. Ce second total s’appelle les journées pondeuses.',
        ],
        table: {
          head: ['Jour', 'Poules présentes', 'Œufs ramassés'],
          rows: [
            ['Lundi', '950', '812'],
            ['Mardi', '948', '805'],
            ['Mercredi', '945', '790'],
            ['Total', '2 843', '2 407'],
          ],
        },
      },
      {
        body: [
          'Le taux des trois jours est de 2 407 ÷ 2 843 × 100, soit 84,7 %. Cette méthode reste juste quand l’effectif change en cours de mois, à cause des mortalités ou d’une réforme.',
        ],
      },
      {
        title: 'Poules présentes ou poules de départ ?',
        body: [
          'Il existe deux calculs, et ils ne se comparent pas. Si 1 000 poules ont été mises en place et qu’il en reste 950, les mêmes 812 œufs donnent 85,5 % sur les poules présentes et 81,2 % sur les poules de départ.',
          'Le premier dit comment pondent les poules vivantes. Le second tient compte des pertes depuis le début, et sert surtout à juger la bande entière. Pour le suivi quotidien, prenez les poules présentes, et gardez toujours le même calcul.',
        ],
      },
      {
        title: 'Quel taux est normal ?',
        body: [
          'Cela dépend d’abord de la souche et de l’âge. La courbe fournie avec vos poussins reste la meilleure référence. À titre de repère, un guide public pour petites exploitations donne les valeurs suivantes.',
        ],
        table: {
          head: ['Âge des poules', 'Taux de ponte attendu'],
          rows: [
            ['5 à 12 mois', '80 à 100 %'],
            ['13 à 18 mois', '75 % ou plus'],
            ['18 à 24 mois', '65 % ou plus'],
            ['Au-delà', '55 % ou plus'],
          ],
        },
      },
      {
        title: 'Un modèle de cahier de ponte',
        body: [
          'Un taux juste demande un cahier bien tenu : une ligne par jour, une page par mois et par ferme. Les poules présentes sont la colonne la plus oubliée, et sans elle il n’y a pas de taux.',
        ],
        table: {
          head: [
            'Date',
            'Alvéoles',
            'Œufs en plus',
            'Total',
            'Cassés',
            'Mortes',
            'Poules présentes',
            'Remarque',
          ],
          rows: [
            ['1er', '27', '5', '815', '2', '0', '950', ''],
            ['2', '27', '0', '810', '1', '2', '948', 'Forte chaleur'],
            ['3', '26', '20', '800', '4', '0', '948', 'Nouvel aliment'],
          ],
        },
      },
      {
        title: 'Les erreurs qui faussent le taux',
        body: ['Quatre causes reviennent souvent quand un taux surprend.'],
        list: [
          'Des poussins ou des poulettes comptés avec les pondeuses : le taux paraît trop bas.',
          'Des mortalités non notées : l’effectif est trop grand, le taux aussi paraît trop bas.',
          'Un ramassage du soir reporté au lendemain : un jour descend, l’autre dépasse la normale.',
          'Les œufs cassés comptés certains jours et pas d’autres : choisissez une règle et gardez-la.',
        ],
      },
      {
        title: 'Quand le taux baisse',
        body: [
          'Une baisse lente suit l’âge des poules. Une chute en quelques jours demande une vérification immédiate : eau coupée, ration réduite ou aliment changé, lumière interrompue, chaleur, stress, maladie. Commencez par l’eau et l’aliment, et appelez un vétérinaire si des poules sont malades ou si la mortalité augmente.',
        ],
        link: {
          href: '/blog/suivre-la-mortalite-des-pondeuses',
          label: 'Suivre la mortalité des pondeuses',
        },
      },
    ],
    sources: [GUIDE_PF, AVIFORUM],
  },
  {
    slug: 'consommation-aliment-pondeuses',
    title:
      'Consommation d’aliment des pondeuses : calculer et éviter la rupture',
    metaTitle: 'Consommation d’aliment d’une poule pondeuse',
    summary:
      'Combien d’aliment prévoir par jour, combien de jours il reste en stock, et à quel moment commander.',
    published: '2026-12-22',
    feature: 'stock-aliment-volaille',
    sections: [
      {
        body: [
          'Une poule en ponte mange autour de 110 à 120 g d’aliment par jour. Ce repère vient d’un guide public pour petites exploitations. La quantité exacte dépend de la souche, de l’âge, de la chaleur et de l’aliment lui-même : suivez la fiche de votre fournisseur.',
        ],
      },
      {
        title: 'Le besoin du jour',
        body: [
          'Multipliez le nombre de poules par la ration en grammes, puis divisez par 1 000 pour obtenir des kilos. Pour 1 000 pondeuses à 115 g, il faut 115 kg par jour, soit un peu plus de deux sacs de 50 kg.',
        ],
      },
      {
        title: 'Combien de jours il reste',
        body: [
          'Divisez le stock par le besoin du jour. Avec 2 000 kg en magasin et 115 kg par jour, il reste 17 jours.',
        ],
      },
      {
        title: 'Quand commander',
        body: [
          'Additionnez le délai de livraison et une marge de sécurité, puis multipliez par le besoin du jour. Avec 5 jours de délai et 3 jours de sécurité, on obtient 8 × 115, soit 920 kg. Quand le stock descend à ce niveau, il est temps de commander.',
          'Augmentez la marge si la route est mauvaise en saison des pluies, ou si votre fournisseur manque parfois de matières premières.',
        ],
        link: {
          href: '/fonctionnalites/stock-aliment-volaille',
          label: 'Être prévenu quand le stock d’aliment baisse',
        },
      },
      {
        title: 'Vérifier la consommation réelle',
        body: [
          'La ration prévue n’est pas toujours celle qui est distribuée. Prenez l’aliment sorti sur le mois, en kilos, multipliez par 1 000 et divisez par les journées pondeuses, c’est-à-dire les poules présentes additionnées jour après jour.',
          'Exemple : 3 600 kg sortis en 30 jours pour 1 000 poules donnent 3 600 000 ÷ 30 000, soit 120 g par poule et par jour.',
        ],
      },
      {
        title: 'Si l’écart est grand',
        body: ['Cherchez dans cet ordre, du plus simple au plus long.'],
        list: [
          'Une erreur de saisie, par exemple des sacs notés comme des kilos.',
          'Un effectif faux, parce que des mortalités ou des réformes manquent.',
          'Du gaspillage : mangeoires trop pleines, mal réglées ou trop basses.',
          'Des pertes au magasin : humidité, rongeurs, sacs percés ou disparus.',
          'Un changement d’aliment ou une période de forte chaleur.',
        ],
      },
      {
        title: 'Ce qu’il faut noter',
        body: [
          'À chaque livraison : la date, la quantité, le prix, le fournisseur. À chaque sortie : la date, la quantité, et la raison si ce n’est pas une distribution normale. Séparez l’aliment des poussins de celui des pondeuses, sinon la ration calculée ne veut plus rien dire.',
        ],
      },
    ],
    sources: [GUIDE_PF, AVIFORUM],
  },
  {
    slug: 'suivre-la-mortalite-des-pondeuses',
    title: 'Suivre la mortalité dans un élevage de pondeuses',
    metaTitle: 'Taux de mortalité des pondeuses : calcul et suivi',
    summary:
      'Comment calculer le taux de mortalité, quel niveau est normal, et ce qu’il faut noter à chaque perte.',
    published: '2026-12-22',
    updated: '2026-12-23',
    feature: 'gestion-cheptel-avicole',
    sections: [
      {
        body: [
          'Le taux de mortalité est le nombre de poules mortes divisé par le nombre de poules au départ, multiplié par 100. Si une ferme perd 5 poules sur 1 000 en quatre semaines, le taux est de 0,5 %.',
        ],
      },
      {
        title: 'Quel niveau est normal ?',
        body: [
          'Un manuel de formation suisse considère comme normales des pertes de 0,4 à 0,6 % par période de 28 jours pendant la ponte.',
          'Ce repère vient d’élevages différents du vôtre. Le plus utile est votre propre courbe : une perte de deux poules par semaine est habituelle dans telle ferme, et un signal dans telle autre.',
        ],
      },
      {
        title: 'Ce qu’il faut noter, le jour même',
        body: ['Une ligne suffit, à condition de l’écrire tout de suite.'],
        list: [
          'La date et le nombre de bêtes.',
          'La catégorie : poussins ou pondeuses.',
          'La cause présumée : maladie, chaleur, prédateur, écrasement, inconnue.',
          'Le nom de la personne qui a fait le constat.',
        ],
      },
      {
        title: 'Séparer les poussins des pondeuses',
        body: [
          'La mortalité des poussins se concentre souvent dans les premiers jours. Mélangée à celle des pondeuses, elle cache un problème chez les adultes, ou en fait croire un. Tenez deux comptes.',
        ],
      },
      {
        title: 'Quand réagir',
        body: [
          'N’attendez pas la fin du mois. Plusieurs mortes le même jour, une hausse sur trois jours, ou des pertes accompagnées d’une baisse de ponte ou d’appétit justifient d’appeler un vétérinaire. Isolez les bêtes malades et ne vendez pas de volailles suspectes.',
          'Avant l’appel, préparez trois chiffres : les mortalités des quatorze derniers jours, le taux de ponte et la quantité d’aliment distribuée. Ils font gagner du temps.',
        ],
      },
      {
        title: 'Corriger l’effectif',
        body: [
          'Chaque mortalité non notée laisse une poule de trop dans le cahier. Au bout de six mois, le taux de ponte paraît plus bas qu’il n’est, et la ration prévue est trop forte. Comptez les bêtes au poulailler de temps en temps, par exemple lors d’une vaccination, et comparez avec le cahier.',
        ],
      },
    ],
    sources: [AVIFORUM],
  },
  {
    slug: 'ce-que-rapporte-une-alveole',
    title: 'Combien coûte une alvéole d’œufs ? Le calcul, étape par étape',
    metaTitle: 'Coût de production d’une alvéole d’œufs : calcul',
    summary:
      'Les dépenses à compter, un exemple complet, et ce que chaque alvéole vous laisse vraiment.',
    published: '2026-09-27',
    updated: '2026-12-22',
    feature: 'cout-production-rentabilite',
    sections: [
      {
        body: [
          'Le coût d’une alvéole est le total des charges d’une période, divisé par les œufs vendables de la même période, multiplié par 30. Le calcul est simple. La difficulté est de n’oublier aucune dépense.',
        ],
      },
      {
        title: 'Les dépenses à compter',
        body: [
          'L’aliment pèse le plus lourd : la South African Poultry Association l’estime à 70 % du coût de production des œufs. Le reste se répartit en plus petits montants, faciles à oublier.',
        ],
        list: [
          'L’aliment distribué pendant le mois, et non l’aliment acheté.',
          'Les salaires, y compris le travail de la famille si vous voulez un coût complet.',
          'L’eau, l’électricité, le carburant.',
          'Les vaccins, les soins, la litière, le nettoyage.',
          'Les alvéoles vides et le transport jusqu’au client.',
          'La part des poules : leur coût jusqu’à la ponte, réparti sur leurs mois de production.',
          'La part du bâtiment et du matériel, répartie de la même façon.',
        ],
      },
      {
        title: 'Un exemple complet',
        body: [
          'Une ferme de 1 000 pondeuses, sur 30 jours. Les montants sont inventés pour montrer le calcul ; remplacez-les par les vôtres.',
        ],
        table: {
          head: ['Dépense du mois', 'Montant en francs'],
          rows: [
            ['Aliment distribué', '1 230 000'],
            ['Salaires', '150 000'],
            ['Part des poules', '120 000'],
            ['Alvéoles vides et transport', '70 000'],
            ['Eau et énergie', '40 000'],
            ['Soins et nettoyage', '30 000'],
            ['Total', '1 640 000'],
          ],
        },
      },
      {
        body: [
          'La ferme a ramassé 25 100 œufs, dont 500 cassés. Il en reste 24 600 à vendre, soit 820 alvéoles. Le coût est de 1 640 000 ÷ 820, soit 2 000 francs par alvéole.',
          'Si l’on divise par tous les œufs ramassés, on trouve 1 960 francs. Ces 40 francs d’écart sont le prix des œufs cassés, et le calcul les cache.',
        ],
      },
      {
        title: 'De l’alvéole à la marge',
        body: [
          'Vendue 2 300 francs, l’alvéole laisse 300 francs. Sur 820 alvéoles, la marge du mois est de 246 000 francs. Une remise de 100 francs ne semble rien : elle retire un tiers de cette marge.',
          'Il reste à vérifier que l’argent est rentré. Une vente à crédit compte dans la marge, pas dans la caisse.',
        ],
      },
      {
        title: 'Les erreurs les plus fréquentes',
        body: ['Elles donnent presque toujours un coût trop bas.'],
        list: [
          'Compter l’achat d’un gros stock d’aliment sur un seul mois, puis rien le mois suivant.',
          'Mélanger les dépenses des poussins, qui ne pondent pas encore, avec celles des pondeuses.',
          'Oublier la part des poules, puis manquer d’argent pour renouveler le cheptel.',
          'Prendre les dépenses d’un mois et la production d’un autre.',
        ],
      },
      {
        title: 'Refaire le calcul chaque mois',
        body: [
          'Le coût bouge avec le prix de l’aliment et avec la ponte. Quand la ponte baisse, les mêmes dépenses se partagent entre moins d’alvéoles. C’est souvent ce coût qui dit qu’il est temps de réformer.',
        ],
        link: {
          href: '/fonctionnalites/cout-production-rentabilite',
          label: 'Lire le coût par alvéole sans refaire le calcul',
        },
      },
    ],
    sources: [SAPA],
  },
];
