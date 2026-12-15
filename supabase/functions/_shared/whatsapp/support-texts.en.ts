// The WhatsApp support assistant, in English (ADR-055, ADR-056).
//
// Same keys as `support-texts.fr.ts`. The escalation email goes to the
// Wousson team and stays in French: only its subject and body live there.

import type { SupportTexts } from './support-texts.fr.ts';
import { supportTexts as fr } from './support-texts.fr.ts';

const FOOTER = 'Type 0 for the menu, 6 to talk to the team.';

const withFooter = (body: string) => `${body}\n\n${FOOTER}`;

export const supportTextsEn: SupportTexts = {
  menu:
    'Hello, I am the Wousson automatic assistant. Reply with a number:\n' +
    '1. Prices and free trial\n' +
    '2. Link my WhatsApp to my account\n' +
    '3. Record egg collection by WhatsApp\n' +
    '4. Cancel or get a refund\n' +
    '5. Invoices and payment method\n' +
    '6. Talk to the team',

  notUnderstood: 'I didn’t understand your request.',

  pricing: withFooter(
    'Wousson costs €22 excl. VAT per month, VAT depending on your country. ' +
      'You get a 14-day free trial, with no commitment. Payment by card via Paddle. ' +
      'Details: https://wousson.com/en/tarifs',
  ),

  link: withFooter(
    'In the Wousson app, open Settings, Security tab, “Record by WhatsApp” section, ' +
      'and tap “Link my WhatsApp” to get a code. ' +
      'Then send here the message WOUSSON followed by the code, within 15 minutes.',
  ),

  entry: withFooter(
    'Once your number is linked, write “hello” here. I offer the entries your account ' +
      'allows: egg collection, deaths or feed used. For a collection, I ask for the farm, ' +
      'then the number of full trays (30 eggs), the loose eggs and the broken eggs. I show ' +
      'you a summary and nothing is recorded before you confirm. Type “cancel” at any time ' +
      'to stop.',
  ),

  cancel: withFooter(
    'You can cancel at any time from your customer area; cancellation takes effect at the ' +
      'end of the paid period. For a refund, write to contact@wousson.com within 14 days ' +
      'of the payment.',
  ),

  billing: withFooter(
    'Your invoices and your card are in the customer area, Subscription section. ' +
      'Payments are handled by Paddle, our official reseller.',
  ),

  human:
    'Noted, the team will answer you as soon as possible (usually within 24 hours). ' +
    'You can write your question here.',

  media: 'I only read text messages. Type 6 to talk to the team.',

  disabled: 'Write your question, the team will answer you.',

  leave: 'You are leaving the assistant. Write “hello” to record an entry.',

  // Stored in the conversation the team reads, and the team email: French.
  mediaPlaceholder: fr.mediaPlaceholder,
  escalationSubject: fr.escalationSubject,
  escalationBody: fr.escalationBody,
};
