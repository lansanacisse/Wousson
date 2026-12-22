import type { FeaturePage } from '../feature-pages';

/**
 * The feature pages, in English. Same slugs and same order as
 * `../feature-pages.ts`, but written for how poultry farmers search in
 * English: « layer farm », « hen-day », « crate » next to « tray ».
 */
export const FEATURE_PAGES: readonly FeaturePage[] = [
  {
    slug: 'suivi-production-oeufs',
    name: 'Egg production tracking',
    meta: {
      title: 'Egg Production Tracking Software for Layer Farms',
      description:
        'Record the day’s eggs in trays, single eggs and broken eggs. The laying rate shows at once, by day, month or year. 14-day free trial, no card.',
    },
    title: 'Track egg production on your layer farm, day by day',
    lead: 'Eggs are entered in trays from the poultry house, and the laying rate shows while you type. You see a drop on the day it starts.',
    problemTitle: 'A drop in lay is often noticed too late',
    problem: [
      'In a notebook, each line looks normal. It is only when you add up the month that trays are missing, and nobody can say which day production began to fall.',
      'Then there are the days nobody wrote down, the days written twice, and broken eggs counted every other day. The monthly total no longer matches what was sold.',
    ],
    solutionTitle: 'What Wousson records and shows',
    solution: [
      {
        title: 'One collection per farm per day',
        body: 'Trays (crates) of 30, single eggs, broken eggs apart. A second collection on the same day is refused: you correct the first one, so nothing is counted twice.',
      },
      {
        title: 'Laying rate without the maths',
        body: 'It shows as you enter the eggs, then by day, month or year. Only laying hens count, never chicks.',
      },
      {
        title: 'Entry by WhatsApp',
        body: 'Your team sends the collection as a text or voice message. Wousson reads it back, and nothing is saved until they confirm.',
      },
      {
        title: 'Missed days can be added',
        body: 'You can go back as far as you need, as long as the month is not closed. An old record book can be brought in.',
      },
      {
        title: 'Egg stock that adds up',
        body: 'A sale larger than the eggs collected is refused. Any gap between production and sales shows straight away.',
      },
      {
        title: 'Every entry has a name',
        body: 'A collection keeps the name of the person who recorded it, and a deletion leaves a trace.',
      },
    ],
    exampleTitle: 'Example: 27 trays and 5 eggs',
    example: [
      'The farm manager collects 27 full trays and 5 eggs. He types 27, then 5, and the screen shows 815 eggs. He adds 2 broken eggs and saves.',
      'The owner, who is not on site, sees the collection appear without reloading the page. If the rate falls three days in a row, the call to the farm is made on day three, not at the end of the month.',
    ],
    faq: [
      {
        question: 'Can I record two collections in one day?',
        answer: [
          'Wousson keeps one collection per farm per day. If you collect in the morning and the evening, update the day’s entry with the new total.',
        ],
      },
      {
        question: 'Do we need a computer on the farm?',
        answer: [
          'No. A phone is enough, with its browser or WhatsApp. You need a connection at the moment you save.',
        ],
      },
      {
        question: 'Are broken eggs included in production?',
        answer: [
          'They are noted separately during the collection, and shown apart from the eggs you can sell.',
        ],
      },
    ],
  },

  {
    slug: 'gestion-cheptel-avicole',
    name: 'Flock and mortality',
    meta: {
      title: 'Layer Flock Management and Mortality Records',
      description:
        'Arrivals, deaths, culls, transfers and point of lay: keep the right bird count for chicks and laying hens on every farm. 14-day free trial.',
    },
    title: 'Manage your layer flock and keep mortality records',
    lead: 'You note the birds that come in and the birds that go out. Wousson keeps the count of chicks and laying hens, and the mortality rate of each.',
    problemTitle: 'How many laying hens do you have today?',
    problem: [
      'Many farms know the bird count on delivery day and estimate it afterwards. A few deaths a week, some spent hens sold, a transfer to another site, and the book no longer matches the house.',
      'A wrong bird count spoils everything that depends on it: the laying rate, the feed to give out, and the number of spent hens left to sell.',
    ],
    solutionTitle: 'What Wousson records and shows',
    solution: [
      {
        title: 'A bird count that keeps itself',
        body: 'Nobody retypes it. It follows the arrivals, deaths, culls and transfers your team records.',
      },
      {
        title: 'Chicks and layers kept apart',
        body: 'Each movement states its category. When pullets start to lay, one step moves them to laying hens.',
      },
      {
        title: 'Deaths with a suspected cause',
        body: 'Number, category, date, and the suspected cause if you know it. The month’s rate is shown for each category.',
      },
      {
        title: 'Mistakes are stopped',
        body: 'You cannot record more deaths than there are birds. The current count is shown before you type.',
      },
      {
        title: 'Transfers between farms',
        body: 'When birds change site, the count goes down on one farm and up on the other.',
      },
      {
        title: 'Spent hen sales linked to the flock',
        body: 'Selling culled hens takes them out of the count in the same step. There is nothing to note twice.',
      },
    ],
    exampleTitle: 'Example: one month of movements',
    example: [
      'A farm starts the month with 1,000 laying hens. It records 6 deaths, sells 40 spent hens and receives 200 hens from another site. The month ends with 1,154 birds.',
      'If a count in the house gives 1,150, the 4 missing birds are looked for in the list of movements, not in people’s memory.',
    ],
    faq: [
      {
        question: 'Does Wousson handle broilers?',
        answer: [
          'No. Wousson is made for layer farms, including the chicks being reared. It does not follow fattening or slaughter.',
        ],
      },
      {
        question: 'Do I have to set up batches or houses first?',
        answer: [
          'No. Birds are counted by farm and by category. Record a first arrival and you can start.',
        ],
      },
      {
        question: 'Can a death recorded by mistake be corrected?',
        answer: [
          'Yes, while the month is open. The entry is deleted, the count is corrected, and the deletion stays on record.',
        ],
      },
    ],
  },

  {
    slug: 'stock-aliment-volaille',
    name: 'Feed stock',
    meta: {
      title: 'Poultry Feed Stock Management for Layer Farms',
      description:
        'Deliveries, feed given out, losses and a low-stock alert: know how much layer feed is left and reorder before you run out. 14-day free trial.',
    },
    title: 'Manage poultry feed stock and stop running out',
    lead: 'Every delivery goes in, every feeding goes out. You know what is left without counting bags, and an alert warns you before you run out.',
    problemTitle: 'Feed is the biggest cost and the least tracked',
    problem: [
      'You find out feed is short on the day the last bag is opened. Then you buy in a hurry at whatever price, or you cut the ration. Either way, laying suffers.',
      'With no record of what goes out, a bag that is lost, spoiled by damp or taken goes unnoticed. It passes for feed eaten.',
    ],
    solutionTitle: 'What Wousson records and shows',
    solution: [
      {
        title: 'Purchases go into stock',
        body: 'You record the feed expense with the quantity delivered. The stock goes up at the same time, with no second entry.',
      },
      {
        title: 'Every issue has a reason',
        body: 'Consumption, loss, adjustment or transfer. Losses no longer hide inside consumption.',
      },
      {
        title: 'The ration goes out with the eggs',
        body: 'If a layer feed has a daily ration set, the day’s egg collection takes the matching quantity out of stock. An issue you already entered is not counted twice.',
      },
      {
        title: 'A low-stock level per item',
        body: 'When stock falls below it, the app warns you. You order in time.',
      },
      {
        title: 'Never a negative stock',
        body: 'The stock is shown before you type, and an issue larger than the stock is refused.',
      },
      {
        title: 'Goods-in and goods-out notes',
        body: 'They are numbered automatically and printed as PDF from the movement itself.',
      },
    ],
    exampleTitle: 'Example: setting the right alert level',
    example: [
      'A farm with 1,000 layers gives 115 g per bird, so 115 kg a day. Its supplier delivers in 5 days, and the farmer wants 3 days in hand.',
      'He needs 8 days of feed when he orders, which is 920 kg. That is the alert level to set. As soon as stock falls below 920 kg, the alert appears.',
    ],
    faq: [
      {
        question: 'Can I track items other than feed?',
        answer: [
          'Yes. Other farm supplies are tracked the same way, with what comes in, what goes out and an alert level.',
        ],
      },
      {
        question: 'How do I correct a stock mistake?',
        answer: [
          'The original movement does not disappear. You record a correction, up or down, and both stay visible.',
        ],
      },
      {
        question: 'Does Wousson formulate feed?',
        answer: [
          'No. Wousson tracks the feed you buy and give out. What goes into the ration remains a matter for your supplier or your technician.',
        ],
      },
    ],
  },

  {
    slug: 'ventes-depenses-ferme-avicole',
    name: 'Sales, expenses and invoices',
    meta: {
      title: 'Poultry Farm Sales, Expenses and Invoices Software',
      description:
        'Egg sales, expenses with a photo of the receipt, customer debts, invoices and stock notes in PDF, in one place. 14-day free trial, no card.',
    },
    title: 'Keep your poultry farm’s sales, expenses and invoices',
    lead: 'What was sold, what was paid, what each customer still owes. Invoices and receipts come out of the same entry.',
    problemTitle: 'The money moves, the records get lost',
    problem: [
      'Receipts in a pocket, a credit sale written on the back of a notebook, a deposit nobody is sure was deducted. At month end you know the cash in the box, not the money still owed to you.',
      'When an accountant, a partner or a bank asks for figures, everything has to be pieced together again.',
    ],
    solutionTitle: 'What Wousson records and shows',
    solution: [
      {
        title: 'A sale in a few steps',
        body: 'Product, quantity, price. Two amounts are enough, the third is worked out, and the last price given to that customer is suggested.',
      },
      {
        title: 'Debts, customer by customer',
        body: 'Part payments are accepted. What is still owed appears on the customer’s record, next to what they bought.',
      },
      {
        title: 'Reminders already written',
        body: 'Wousson prepares a WhatsApp or SMS message listing unpaid sales and the total. You send it from your own number.',
      },
      {
        title: 'Expenses with their receipt',
        body: 'Take a photo of the receipt as you record the expense. A filter lists the expenses that have none.',
      },
      {
        title: 'Invoices, receipts and notes in PDF',
        body: 'Four documents, numbered automatically and printed from an entry that already exists. Nothing is typed twice.',
      },
      {
        title: 'Exports for your accountant',
        body: 'A month or a year of entries as a CSV file, the monthly report and a customer statement as PDF.',
      },
    ],
    exampleTitle: 'Example: a sale paid by half',
    example: [
      'A customer takes 50 trays and pays half. The farm manager records the sale, then the payment. The invoice comes out in PDF, so does the receipt, and the other half becomes a debt in the customer’s name.',
      'Two weeks later the owner opens the record, taps the reminder button, and the message leaves with the date, the amount and the total owed.',
    ],
    faq: [
      {
        question: 'Does Wousson replace accounting software?',
        answer: [
          'No. It keeps the farm’s sales, expenses and debts, and exports them. Tax returns and annual accounts stay with your accountant.',
        ],
      },
      {
        question: 'Which currencies can I use for my farm?',
        answer: [
          'Guinean franc (GNF), CFA franc (XOF or XAF), euro or US dollar. You choose at the start, before the first amount is recorded.',
        ],
      },
      {
        question: 'Who can see the farm’s money?',
        answer: [
          'The person in charge sees everything. A farm manager sees sales or expenses only if that work was assigned to them.',
        ],
      },
    ],
  },

  {
    slug: 'cout-production-rentabilite',
    name: 'Cost per tray and profitability',
    meta: {
      title: 'Poultry Farm Profitability and Egg Cost Software',
      description:
        'What does a tray cost you, and what does the farm earn? Wousson shows cost per tray and net margin by day, month or year. 14-day free trial.',
    },
    title: 'Know your cost per tray and your layer farm’s profit',
    lead: 'The production cost of a tray and the net margin are less than three clicks away, built from what your team records every day.',
    problemTitle: 'Selling a lot is not the same as making money',
    problem: [
      'Everyone knows the selling price of a tray (or crate) of eggs. Hardly anyone knows its cost. While it stays a guess, you cannot say whether a discount for a big buyer still leaves a profit.',
      'Working it out by hand means gathering feed, wages, power, treatments and egg production for the same month. People do it once, then give up.',
    ],
    solutionTitle: 'What Wousson shows',
    solution: [
      {
        title: 'The cost of a tray',
        body: 'For a day, a month or a year, following the expenses and the production you record.',
      },
      {
        title: 'The net margin',
        body: 'You see the months when it rises and the months when it falls.',
      },
      {
        title: 'The detail behind each figure',
        body: 'Tap an amount to open what it is made of. You know which expense weighed on the month.',
      },
      {
        title: 'Rearing costs kept apart',
        body: 'The cost of chicks that are not laying yet is shown next to it, without inflating the cost of a tray.',
      },
      {
        title: 'A closed month stays closed',
        body: 'Once you have checked and closed a month, its figures are fixed. You can show them to a partner or a bank.',
      },
      {
        title: 'The monthly report in PDF',
        body: 'The person in charge exports it to print or send.',
      },
    ],
    exampleTitle: 'Example: should you give the discount?',
    example: [
      'A trader asks for 5% off in return for regular orders. The tray sells at 2,300 and the screen shows a cost of 2,000 for the month. With the discount it would go at 2,185, leaving 185 per tray instead of 300.',
      'The answer is yours, but you make it with two figures in front of you. These amounts are invented for the example.',
    ],
    faq: [
      {
        question: 'What do I need to record to get a reliable cost?',
        answer: [
          'Egg collections, feed given out with its purchase price, and the farm’s other expenses. If something is missing, Wousson says so instead of showing a wrong figure.',
        ],
      },
      {
        question: 'Can I look at several months together?',
        answer: [
          'Yes. Periods follow each other on screen, and a month with no entries stays visible instead of vanishing.',
        ],
      },
      {
        question: 'Does Wousson guarantee better profits?',
        answer: [
          'No software can. It shows what the farm costs and what it earns; the decisions stay yours.',
        ],
      },
    ],
  },

  {
    slug: 'plusieurs-fermes-avicoles',
    name: 'Several farms and teams',
    meta: {
      title: 'Multi-Farm Poultry Management Software for Layers',
      description:
        'Follow all your layer farms from one account: birds, eggs, stock and money for each site, with rights for each person. 14-day free trial.',
    },
    title: 'Run several poultry farms from one account',
    lead: 'Each site keeps its own birds, eggs, stock and accounts. You move from one to the next without travelling, at the same price however many you have.',
    problemTitle: 'One more farm, many more calls',
    problem: [
      'With two or three sites, the owner spends the evening on the phone asking for the day’s figures. Everyone gives them in their own way, and they get copied out again.',
      'And when a farm manager leaves, the record book sometimes leaves too.',
    ],
    solutionTitle: 'What Wousson lets you do',
    solution: [
      {
        title: 'As many farms as you need',
        body: 'Open a farm by giving it a name, then record its starting bird count. The subscription does not change.',
      },
      {
        title: 'Each manager on their own farm',
        body: 'They see and record only what concerns their site. The person in charge sees the whole organisation.',
      },
      {
        title: 'Rights by type of work',
        body: 'Eggs and birds, feed and stock, sales, expenses: you give each person what they are responsible for.',
      },
      {
        title: 'Money stays private',
        body: 'Someone who handles the egg collection sees neither sales, nor expenses, nor margins.',
      },
      {
        title: 'Transfers from site to site',
        body: 'Birds leave one farm and enter the other. Both counts stay right.',
      },
      {
        title: 'The history stays with the business',
        body: 'When someone leaves, their access stops at once. Their entries stay, under their name.',
      },
    ],
    exampleTitle: 'Example: two sites, three people',
    example: [
      'An owner has two farms, a manager on each, and someone who handles sales. The managers are given eggs, birds and stock for their own site. The third person is given sales.',
      'The owner opens the first farm, reads the month’s laying rate and margin, then moves to the second. No phone call was needed.',
    ],
    faq: [
      {
        question: 'Does the price go up with the number of farms?',
        answer: [
          'No. The monthly subscription covers as many farms and members as you need.',
        ],
      },
      {
        question: 'What happens to a farm that stops?',
        answer: [
          'It is closed, not deleted. It leaves the daily work, keeps its history readable, and can be reopened.',
        ],
      },
      {
        question: 'Can another business see my figures?',
        answer: [
          'No. Each organisation sees only its own farms, and the Wousson team has no access to your collections, sales or margins.',
        ],
      },
    ],
  },
];
