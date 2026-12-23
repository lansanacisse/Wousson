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
    updated: '2026-12-23',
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
        title: 'A record sheet to copy',
        body: [
          'A correct rate needs a well-kept record: one line per day, one page per month and per farm. Hens present is the column most often left out, and without it there is no rate.',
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
    sources: [SAPA, GUIDE_PF, AVIFORUM],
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
    updated: '2026-12-23',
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
          'A Swiss training manual treats losses of 0.4 to 0.6% per 28-day period as normal during lay.',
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
    sources: [AVIFORUM],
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
