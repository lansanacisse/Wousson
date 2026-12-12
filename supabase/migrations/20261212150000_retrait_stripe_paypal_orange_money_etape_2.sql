-- Retrait de Stripe, PayPal et Orange Money : second temps (ADR-054).
--
-- Lu en production le 12 décembre 2026 : aucune ligne de `subscriptions`,
-- `subscription_payments` ni `subscription_events` ne cite ces trois codes
-- (seulement `manual` et `paddle`). Les trois clés étrangères vers
-- `payment_providers` sont en `on delete restrict` : si un historique en
-- citait un au moment du push, la migration échouerait sans rien supprimer.
--
-- Aucun type énuméré à reconstruire : `payment_provider` a disparu dès
-- 20260901082457, la liste est la table elle-même. Aucune colonne ni fonction
-- propre à ces fournisseurs : `checkout_ttl` et `supports_provider_subscription`
-- servent Paddle, et aucune fonction de la base ne nomme ces codes.
--
-- `payments.method = 'orange_money'` reste : c'est la façon dont le client
-- d'une ferme règle un achat, sans lien avec l'abonnement à Wousson.

delete from public.payment_providers
where code in ('orange_money', 'paypal', 'stripe');

comment on table public.payment_providers is
  'Moyens de paiement connus. Paddle est le seul en service (ADR-054). Un fournisseur s’ajoute par une ligne et un adaptateur, jamais par une migration de contrainte.';
