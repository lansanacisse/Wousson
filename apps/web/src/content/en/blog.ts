import type { BlogArticle } from '../blog';

const GUIDE_PF = {
  label:
    'Guide to laying hens on small farms, on the French Polynesia agriculture department website (in French)',
  href: 'https://www.service-public.pf/dag/wp-content/uploads/sites/28/2024/09/DAG-BAT3.pdf',
} as const;
const AVIFORUM = {
  label:
    'Planning and assessing production, poultry training manual on the Aviforum website, Switzerland (in French)',
  href: 'https://www.aviforum.ch/fr/Portaldata/1/Resources/wissen/lehrmittel/6_Planen_f_low.pdf',
} as const;
const FELLAH = {
  label:
    'Management techniques for table-egg layer farms, Fellah Trade, Morocco (in French)',
  href: 'https://www.fellah-trade.com/ressources/pdf/Elevage_poules_pondeuses.pdf',
} as const;
const SAPA = {
  label:
    'Commercial Layers, training module of the South African Poultry Association, 2013',
  href: 'https://sapoultry.co.za/pdf-training/commercial-layers.pdf',
} as const;

/** The blog, in English. Same slugs and same order as `../blog.ts`. */
export const BLOG_ARTICLES: readonly BlogArticle[] = [
  {
    slug: 'calculer-le-taux-de-ponte',
    title: 'How to calculate hen-day egg production',
    metaTitle: 'Hen-Day Egg Production: Formula and Example',
    summary:
      'The daily formula, the monthly one, a worked example, and the mistakes that throw your laying rate off.',
    published: '2026-12-22',
    feature: 'suivi-production-oeufs',
    sections: [
      {
        body: [
          'Hen-day production, or laying rate, tells you how many eggs 100 hens lay in a day. Divide the eggs collected by the hens present, then multiply by 100.',
          'Example: 950 hens present and 812 eggs collected give 812 ÷ 950 × 100, which is 85.5%.',
        ],
      },
      {
        title: 'Over a week or a month',
        body: [
          'Do not average the daily rates. Add up the eggs for the period, add up the hens present each day, then divide the first total by the second. That second total is called hen-days.',
        ],
        table: {
          head: ['Day', 'Hens present', 'Eggs collected'],
          rows: [
            ['Monday', '950', '812'],
            ['Tuesday', '948', '805'],
            ['Wednesday', '945', '790'],
            ['Total', '2,843', '2,407'],
          ],
        },
      },
      {
        body: [
          'The rate for the three days is 2,407 ÷ 2,843 × 100, or 84.7%. This method stays right when the number of birds changes during the month because of deaths or culling.',
        ],
      },
      {
        title: 'Hen-day or hen-housed?',
        body: [
          'These are two different figures and cannot be compared. If 1,000 hens were housed and 950 remain, the same 812 eggs give 85.5% hen-day and 81.2% hen-housed.',
          'Hen-day tells you how the living hens are laying. Hen-housed also carries the losses since the start, so it is better for judging the whole flock. For daily follow-up use hen-day, and always keep the same method.',
        ],
      },
      {
        title: 'What is a normal rate?',
        body: [
          'It depends first on the strain and the age. The curve supplied with your chicks is the best reference. As a rough guide, a public handbook for small farms gives these values.',
        ],
        table: {
          head: ['Age of the hens', 'Expected laying rate'],
          rows: [
            ['5 to 12 months', '80 to 100%'],
            ['13 to 18 months', '75% or more'],
            ['18 to 24 months', '65% or more'],
            ['Older', '55% or more'],
          ],
        },
      },
      {
        title: 'Mistakes that distort the rate',
        body: ['Four causes come up again and again when a rate looks odd.'],
        list: [
          'Chicks or pullets counted with the layers: the rate looks too low.',
          'Deaths not recorded: the bird count is too high, so the rate looks too low again.',
          'An evening collection written on the next day: one day drops, the other goes above normal.',
          'Broken eggs counted on some days only: choose one rule and keep to it.',
        ],
      },
      {
        title: 'When the rate drops',
        body: [
          'A slow decline follows the age of the hens. A fall within a few days needs checking at once: water cut off, less feed or a different feed, lights interrupted, heat, stress, disease. Start with water and feed, and call a vet if birds are sick or deaths are rising.',
        ],
        link: {
          href: '/blog/suivre-la-mortalite-des-pondeuses',
          label: 'Tracking layer mortality',
        },
      },
    ],
    sources: [SAPA, GUIDE_PF, FELLAH, AVIFORUM],
  },
  {
    slug: 'consommation-aliment-pondeuses',
    title: 'Layer feed consumption: work it out and never run short',
    metaTitle: 'Layer Feed Consumption per Day: How to Plan',
    summary:
      'How much feed to plan per day, how many days are left in store, and when to place the next order.',
    published: '2026-12-22',
    feature: 'stock-aliment-volaille',
    sections: [
      {
        body: [
          'A hen in lay eats around 110 to 120 g of feed a day, according to a public handbook for small farms. The exact amount depends on the strain, the age, the heat and the feed itself, so follow your supplier’s sheet.',
        ],
      },
      {
        title: 'What you need per day',
        body: [
          'Multiply the number of hens by the ration in grams, then divide by 1,000 to get kilos. For 1,000 layers at 115 g, you need 115 kg a day, a little more than two 50 kg bags.',
        ],
      },
      {
        title: 'How many days are left',
        body: [
          'Divide the stock by the daily need. With 2,000 kg in store and 115 kg a day, you have 17 days.',
        ],
      },
      {
        title: 'When to order',
        body: [
          'Add the delivery time to a safety margin, then multiply by the daily need. With 5 days for delivery and 3 days of safety, that is 8 × 115, or 920 kg. When stock falls to that level, it is time to order.',
          'Keep a larger margin if roads are bad in the rainy season, or if your supplier sometimes runs out of raw materials.',
        ],
        link: {
          href: '/fonctionnalites/stock-aliment-volaille',
          label: 'Get a warning when feed stock runs low',
        },
      },
      {
        title: 'Check what is really eaten',
        body: [
          'The planned ration is not always the one given out. Take the feed used over the month in kilos, multiply by 1,000, and divide by the hen-days, meaning the hens present added up day after day.',
          'Example: 3,600 kg used in 30 days for 1,000 hens is 3,600,000 ÷ 30,000, or 120 g per hen per day.',
        ],
      },
      {
        title: 'If the gap is large',
        body: ['Look in this order, from the simplest to the longest.'],
        list: [
          'A recording mistake, such as bags written down as kilos.',
          'A wrong bird count, because deaths or culls are missing.',
          'Waste: feeders too full, badly set or too low.',
          'Losses in the store: damp, rats, torn or missing bags.',
          'A change of feed, or a spell of hot weather.',
        ],
      },
      {
        title: 'What to write down',
        body: [
          'For each delivery: date, quantity, price, supplier. For each issue: date, quantity, and the reason if it is not a normal feeding. Keep chick feed apart from layer feed, otherwise the ration you work out means nothing.',
        ],
      },
    ],
    sources: [GUIDE_PF, AVIFORUM],
  },
  {
    slug: 'suivre-la-mortalite-des-pondeuses',
    title: 'Tracking mortality on a layer farm',
    metaTitle: 'Layer Mortality Rate: How to Calculate and Track',
    summary:
      'How to work out the mortality rate, what level is normal, and what to write down for each loss.',
    published: '2026-12-22',
    feature: 'gestion-cheptel-avicole',
    sections: [
      {
        body: [
          'The mortality rate is the number of dead birds divided by the number at the start, multiplied by 100. If a farm loses 5 hens out of 1,000 in four weeks, the rate is 0.5%.',
        ],
      },
      {
        title: 'What level is normal?',
        body: [
          'A Swiss training manual treats losses of 0.4 to 0.6% per 28-day period as normal during lay. A Moroccan technical paper gives 8 to 10% over the whole laying period, and 5 to 10% while pullets are reared.',
          'Those farms are not yours. Your own curve is more useful: two dead hens a week is routine on one farm and a warning on another.',
        ],
      },
      {
        title: 'What to write down, the same day',
        body: ['One line is enough, provided it is written straight away.'],
        list: [
          'The date and the number of birds.',
          'The category: chicks or laying hens.',
          'The suspected cause: disease, heat, predator, crushing, unknown.',
          'The name of the person who found them.',
        ],
      },
      {
        title: 'Keep chicks and layers apart',
        body: [
          'Chick losses are often concentrated in the first few days. Mixed with the layers, they hide a problem among the adults, or suggest one that is not there. Keep two counts.',
        ],
        link: {
          href: '/blog/poussins-et-pondeuses',
          label: 'Why chicks and laying hens are counted apart',
        },
      },
      {
        title: 'When to act',
        body: [
          'Do not wait for the end of the month. Several deaths on one day, a rise over three days, or losses together with fewer eggs or less appetite are reasons to call a vet. Isolate sick birds and do not sell poultry you have doubts about.',
          'Before you call, have three figures ready: deaths over the last fourteen days, the laying rate, and the feed given out. They save time.',
        ],
      },
      {
        title: 'Keep the bird count right',
        body: [
          'Every death left out leaves one hen too many in the book. After six months the laying rate looks lower than it is, and the planned ration is too high. Count the birds in the house from time to time, at vaccination for instance, and compare with the book.',
        ],
      },
    ],
    sources: [AVIFORUM, FELLAH],
  },
  {
    slug: 'indicateurs-ferme-pondeuses',
    title: 'The figures to watch on a layer farm',
    metaTitle: '7 Layer Farm KPIs Worth Tracking',
    summary:
      'Seven figures are enough to run a layer farm: which to read each day, each week and each month.',
    published: '2026-12-22',
    feature: 'cout-production-rentabilite',
    sections: [
      {
        body: [
          'Too many figures put people off. A layer farm can be run on seven of them, as long as you read each at the right pace and know what to do when it moves.',
        ],
        table: {
          head: ['Figure', 'How often', 'What it tells you'],
          rows: [
            ['Eggs collected', 'Every day', 'Is production coming in?'],
            ['Laying rate', 'Every day', 'Are the hens laying well?'],
            ['Broken eggs', 'Every week', 'Are eggs handled with care?'],
            ['Mortality', 'Every week', 'Is the flock healthy?'],
            ['Feed per hen', 'Every week', 'Is feed being wasted or lost?'],
            ['Cost per tray', 'Every month', 'Above what price do I earn?'],
            [
              'Margin and debts',
              'Every month',
              'Did I make money, and was I paid?',
            ],
          ],
        },
      },
      {
        title: 'Every day: the eggs',
        body: [
          'Read the eggs collected and the laying rate together. If eggs fall but the rate holds, you have fewer hens. If the rate falls, the hens are laying less.',
        ],
        link: {
          href: '/blog/calculer-le-taux-de-ponte',
          label: 'Calculate hen-day production',
        },
      },
      {
        title: 'Every week: breakage, losses, feed',
        body: [
          'Compare broken eggs with the total collected: 24 broken out of 1,200 is 2%. A rise often comes from the nests, from transport, or from feed short of calcium.',
          'Read feed per hen next to egg production. If feed use rises and eggs do not follow, look for waste, a loss in the store or a recording mistake.',
        ],
        link: {
          href: '/blog/consommation-aliment-pondeuses',
          label: 'Work out feed consumption',
        },
      },
      {
        title: 'Every month: the money',
        body: [
          'Cost per tray gives you your floor price. The margin tells you what the farm earned. Debts tell you whether that money came in: a good margin with many unpaid sales does not pay for the next load of feed.',
        ],
        link: {
          href: '/blog/ce-que-rapporte-une-alveole',
          label: 'Work out the cost of a tray',
        },
      },
      {
        title: 'Compare the farm with itself',
        body: [
          'Published references come from other climates, other strains and other houses. Compare your farm first with what it did last month. If you have several sites, compare them when the hens are the same age.',
        ],
      },
    ],
  },
  {
    slug: 'passer-du-cahier-au-logiciel',
    title: 'Moving from a farm record book to software',
    metaTitle: 'From Poultry Record Book to Farm Software',
    summary:
      'When the notebook is no longer enough, how to choose a tool, and how to switch without losing your history.',
    published: '2026-12-22',
    feature: 'ventes-depenses-ferme-avicole',
    sections: [
      {
        body: [
          'A well-kept book beats badly filled software. With one house and one person, paper can do the job for a long time. The question comes up when several people write, or when a simple question can no longer be answered quickly.',
        ],
      },
      {
        title: 'Signs that the book is no longer enough',
        body: [
          'Two or three of these are reason enough to try something else.',
        ],
        list: [
          'You phone the farm to learn how many eggs came in.',
          'Nobody knows exactly how many hens are left.',
          'You do not know what a tray costs you.',
          'A customer disputes what they owe, and nothing settles it.',
          'Monthly figures are worked out by hand, and change every time.',
        ],
      },
      {
        title: 'Questions to ask before you choose',
        body: [
          'Put them to every supplier, us included. A vague answer is an answer.',
        ],
        list: [
          'Is it made for layers, with trays and laying rate?',
          'Does it work without a network? Wousson, for one, needs a connection to save.',
          'What does it cost with all your farms and your whole team?',
          'Can you limit what each person sees, money above all?',
          'Can you export your data, and still read it after you stop paying?',
        ],
      },
      {
        title: 'Switching in four steps',
        body: [
          'Start on the first of a month, so your first report is a full one.',
        ],
        list: [
          'Really count the birds, layers and chicks apart, and weigh or count the feed in store.',
          'Record that starting point, then the customers who owe you money.',
          'Keep the book and the software side by side for two weeks, and compare every evening.',
          'When both say the same thing, stop the book. Bring in past months only if you need them.',
        ],
      },
      {
        title: 'Why it fails',
        body: [
          'The tool is rarely to blame. The change fails when nobody is in charge of recording, when everything is tracked from day one, or when the owner never looks at the figures. Start with eggs, add feed the week after, then sales and expenses.',
        ],
        link: {
          href: '/tarifs',
          label: 'See the price and how the trial works',
        },
      },
    ],
  },
  {
    slug: 'tenir-la-collecte-au-quotidien',
    title: 'How to keep a reliable egg production record',
    metaTitle: 'Egg Production Record Sheet: Template and Method',
    summary:
      'The columns you need, a template to copy, and the habits that stop days from going missing.',
    published: '2026-09-27',
    updated: '2026-12-22',
    feature: 'suivi-production-oeufs',
    sections: [
      {
        body: [
          'An egg record says each day what the hens produced and how many hens there were. Every other figure on the farm depends on it: a day forgotten or counted twice spoils the whole month.',
        ],
      },
      {
        title: 'A template to copy',
        body: [
          'One line per day, one page per month and per farm. These are the useful columns, with three days filled in as an example.',
        ],
        table: {
          head: [
            'Date',
            'Trays',
            'Extra eggs',
            'Total',
            'Broken',
            'Dead',
            'Hens present',
            'Note',
          ],
          rows: [
            ['1', '27', '5', '815', '2', '0', '950', ''],
            ['2', '27', '0', '810', '1', '2', '948', 'Very hot'],
            ['3', '26', '20', '800', '4', '0', '948', 'New feed'],
          ],
        },
      },
      {
        title: 'Count trays, then single eggs',
        body: [
          'A tray, called a crate in some countries, holds 30 eggs. Count the full trays, then the eggs left over: 27 trays and 5 eggs make 27 × 30 + 5, or 815. Write both numbers and the total, so a mistake shows at once.',
          'Count broken eggs separately, while collecting. By the next day nobody remembers.',
        ],
      },
      {
        title: 'Write how many hens are present',
        body: [
          'This is the column most often left out. Without it you cannot work out a correct laying rate. Start from the day before, take off deaths and culls, add arrivals.',
        ],
        link: {
          href: '/blog/calculer-le-taux-de-ponte',
          label: 'Calculate the laying rate from your record',
        },
      },
      {
        title: 'Four habits that make the difference',
        body: ['They hold on paper as much as on a phone.'],
        list: [
          'One person in charge each day, with their name on the page.',
          'Write on the spot, right after collecting, never from memory at night.',
          'Write zero when there is nothing: an empty box does not say whether the work was done.',
          'Note anything unusual: heat, water cut, change of feed, vaccination.',
        ],
      },
      {
        title: 'Recovering a missed day',
        body: [
          'Do not make up an average. Work back from sales and the trays left to find the production, and write that the line was rebuilt.',
          'In Wousson, a past day can still be recorded while its month is open, and a second collection on the same day is refused. An old book can be brought in that way.',
        ],
      },
    ],
    sources: [GUIDE_PF],
  },
  {
    slug: 'poussins-et-pondeuses',
    title: 'Chicks and laying hens: two populations, one flock',
    summary:
      'Why Wousson counts chicks separately, and how a chick becomes a ' +
      'laying hen.',
    published: '2026-09-27',
    feature: 'gestion-cheptel-avicole',
    sections: [
      {
        body: [
          'A laying hen farm often raises two populations at once: chicks ' +
            'that are growing, and hens that are laying. Mixing them into ' +
            'one figure blurs everything you want to read afterwards.',
        ],
      },
      {
        title: 'A category, not a new object',
        body: [
          'In Wousson, the category is carried by each movement: an ' +
            'arrival, a death or a cull says whether it concerns chicks or ' +
            'laying hens. There is nothing to create before you start.',
        ],
      },
      {
        title: 'Moving into lay is a decision',
        body: [
          'A chick does not become a laying hen with age: it becomes one ' +
            'when you decide, by moving it into lay. The number of birds ' +
            'does not change, only their category.',
        ],
      },
      {
        title: 'A headcount that keeps itself up to date',
        body: [
          'The headcount is never typed in. It is rebuilt from the recorded ' +
            'movements, for each category, and each indicator looks at the ' +
            'population it concerns.',
        ],
      },
    ],
  },
  {
    slug: 'ce-que-rapporte-une-alveole',
    title: 'What does a tray of eggs cost to produce? A worked example',
    metaTitle: 'Egg Production Cost per Tray: Worked Example',
    summary:
      'Which expenses to count, a full example, and what each tray really leaves you.',
    published: '2026-09-27',
    updated: '2026-12-22',
    feature: 'cout-production-rentabilite',
    sections: [
      {
        body: [
          'The cost of a tray is all the costs of a period, divided by the eggs you can sell from that same period, multiplied by 30. The sum is simple. The hard part is leaving nothing out.',
        ],
      },
      {
        title: 'Which expenses to count',
        body: [
          'Feed weighs the most: the South African Poultry Association puts it at 70% of the cost of producing eggs. The rest is made of smaller amounts that are easy to forget.',
        ],
        list: [
          'Feed given out during the month, not feed bought.',
          'Wages, including family work if you want the full cost.',
          'Water, electricity, fuel.',
          'Vaccines, treatments, litter, cleaning.',
          'Empty trays and transport to the customer.',
          'A share of the hens: what they cost up to point of lay, spread over their laying months.',
          'A share of the building and equipment, spread the same way.',
        ],
      },
      {
        title: 'A full example',
        body: [
          'A farm with 1,000 layers, over 30 days. The amounts are invented to show the method; replace them with yours, in your own currency.',
        ],
        table: {
          head: ['Expense for the month', 'Amount'],
          rows: [
            ['Feed given out', '1,230,000'],
            ['Wages', '150,000'],
            ['Share of the hens', '120,000'],
            ['Empty trays and transport', '70,000'],
            ['Water and power', '40,000'],
            ['Treatments and cleaning', '30,000'],
            ['Total', '1,640,000'],
          ],
        },
      },
      {
        body: [
          'The farm collected 25,100 eggs, 500 of them broken. That leaves 24,600 to sell, or 820 trays. The cost is 1,640,000 ÷ 820, so 2,000 per tray.',
          'Divide by every egg collected and you get 1,960 instead. The 40 of difference is the price of the broken eggs, and that sum hides it.',
        ],
      },
      {
        title: 'From cost to margin',
        body: [
          'Sold at 2,300, a tray leaves 300. Over 820 trays, the margin for the month is 246,000. A discount of 100 looks small, yet it takes away a third of that margin.',
          'Then check that the money came in. A credit sale counts in the margin, not in the cash box.',
        ],
      },
      {
        title: 'The most common mistakes',
        body: ['Nearly all of them give a cost that is too low.'],
        list: [
          'Charging a large feed purchase to one month, then nothing to the next.',
          'Mixing the expenses of chicks that are not laying yet with those of the layers.',
          'Leaving out the share of the hens, then lacking the money to replace the flock.',
          'Using one month’s expenses with another month’s eggs.',
        ],
      },
      {
        title: 'Do it again every month',
        body: [
          'The cost moves with the price of feed and with egg production. When laying falls, the same expenses are shared between fewer trays. That cost is often what tells you it is time to cull.',
        ],
        link: {
          href: '/fonctionnalites/cout-production-rentabilite',
          label: 'Read your cost per tray without redoing the sums',
        },
      },
    ],
    sources: [SAPA],
  },
];
