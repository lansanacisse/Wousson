import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/billing/domain/billing.dart';

/// L'affichage repond comme `app.organization_write_locked` (ADR-038).
void main() {
  SubscriptionState etat(String status, Duration fin, {bool pilote = true}) =>
      SubscriptionState(
        status: status,
        currentPeriodEnd: DateTime.now().add(fin),
        managedByProvider: pilote,
      );

  group('sept jours de grâce pour un abonnement piloté', () {
    test('un impayé en cours de période laisse écrire', () {
      final s = etat('past_due', const Duration(days: 10));
      expect(s.isLocked, isFalse);
      expect(s.graceEnd, isNotNull);
    });

    test('trois jours après l’échéance, la saisie reste ouverte', () {
      final s = etat('active', const Duration(days: -3));
      expect(s.isLocked, isFalse);
      expect(
        s.graceEnd!.difference(DateTime.now()).inHours,
        inInclusiveRange(95, 96),
      );
    });

    test('huit jours après, elle est suspendue', () {
      final s = etat('past_due', const Duration(days: -8));
      expect(s.isLocked, isTrue);
      expect(s.graceEnd, isNull);
    });

    test('un abonnement payé n’est pas en grâce', () {
      expect(etat('active', const Duration(days: 20)).graceEnd, isNull);
    });

    test('résilié, il est suspendu tout de suite', () {
      expect(etat('cancelled', const Duration(days: 20)).isLocked, isTrue);
    });
  });

  group('un essai n’a jamais de grâce, même relié au fournisseur', () {
    test('échu depuis trois jours, il est suspendu', () {
      final s = etat('trialing', const Duration(days: -3));
      expect(s.isLocked, isTrue);
      expect(s.graceEnd, isNull);
    });

    test('en cours, il laisse écrire', () {
      expect(etat('trialing', const Duration(days: 3)).isLocked, isFalse);
    });
  });

  group('un abonnement manuel garde son échéance sèche', () {
    test('un impayé sans fournisseur a aussi sept jours de grâce', () {
      final s = etat('past_due', const Duration(days: -3), pilote: false);
      expect(s.isLocked, isFalse);
      expect(s.graceEnd, isNotNull);
    });

    test('huit jours après l’échéance, un impayé sans fournisseur suspend', () {
      final s = etat('past_due', const Duration(days: -8), pilote: false);
      expect(s.isLocked, isTrue);
      expect(s.graceEnd, isNull);
    });

    test('l’échéance passée suspend sans délai', () {
      expect(
        etat('active', const Duration(hours: -1), pilote: false).isLocked,
        isTrue,
      );
    });
  });

  group('la carte se paie en euros', () {
    const carte = PaymentMethodOption(
      code: 'paddle',
      label: 'Carte bancaire',
      kind: 'card',
      currencies: <String>['EUR'],
      hostedCheckout: true,
    );
    const offre = PlanOffer(
      code: 'standard',
      name: 'Wousson',
      billingInterval: 'month',
      prices: <PlanPrice>[
        PlanPrice(currency: 'GNF', amount: 150000, billingInterval: 'month'),
        PlanPrice(currency: 'EUR', amount: 22, billingInterval: 'month'),
      ],
    );

    test('une organisation en francs guinéens voit 22 EUR', () {
      final prix = offre.priceFor(carte, preferredCurrency: 'GNF')!;
      expect(prix.currency, 'EUR');
      expect(prix.amount, 22);
    });

    test('une organisation en euros voit 22 EUR', () {
      expect(offre.priceFor(carte, preferredCurrency: 'EUR')!.amount, 22);
    });
  });

  group('la date dite sous « Saisie suspendue » n’est jamais future', () {
    test('résilié avant l’échéance : la date de résiliation', () {
      final resiliation = DateTime.now().subtract(const Duration(hours: 2));
      final s = SubscriptionState(
        status: 'cancelled',
        currentPeriodEnd: DateTime.now().add(const Duration(days: 31)),
        cancelledAt: resiliation,
        managedByProvider: true,
      );
      expect(s.isLocked, isTrue);
      expect(s.cancelledOn, resiliation);
      expect(s.periodEndedOn, isNull);
    });

    test('résilié sans date connue : aucune date', () {
      final s = SubscriptionState(
        status: 'cancelled',
        currentPeriodEnd: DateTime.now().add(const Duration(days: 31)),
      );
      expect(s.cancelledOn, isNull);
      expect(s.periodEndedOn, isNull);
    });

    test('une résiliation datée dans le futur ne se dit pas', () {
      final s = SubscriptionState(
        status: 'cancelled',
        cancelledAt: DateTime.now().add(const Duration(days: 1)),
      );
      expect(s.cancelledOn, isNull);
    });

    test('expiré, échéance passée : l’échéance', () {
      final fin = DateTime.now().subtract(const Duration(days: 3));
      final s = SubscriptionState(status: 'expired', currentPeriodEnd: fin);
      expect(s.periodEndedOn, fin);
    });

    test('expiré, échéance future : aucune date', () {
      final s = SubscriptionState(
        status: 'expired',
        currentPeriodEnd: DateTime.now().add(const Duration(days: 3)),
      );
      expect(s.isLocked, isTrue);
      expect(s.periodEndedOn, isNull);
    });

    test('essai échu : sa fin', () {
      final s = etat('trialing', const Duration(days: -2));
      expect(s.periodEndedOn, s.currentPeriodEnd);
    });

    test('ouvert, aucune date de fin passée', () {
      expect(etat('active', const Duration(days: 10)).periodEndedOn, isNull);
      expect(etat('active', const Duration(days: 10)).cancelledOn, isNull);
    });

    test('la résiliation se lit de la ligne serveur', () {
      final s = SubscriptionState.fromRow(<String, dynamic>{
        'status': 'cancelled',
        'current_period_end': '2027-01-12T10:00:00Z',
        'cancelled_at': '2026-12-12T10:00:00Z',
        'provider_subscription_id': 'sub_1',
      });
      expect(s.cancelledAt, DateTime.utc(2026, 12, 12, 10));
      expect(s.isCancelled, isTrue);
    });
  });

  group('le dernier refus se lit des règlements du serveur', () {
    SubscriptionPayment reglement(PaymentStatus status, DateTime le) =>
        SubscriptionPayment(
          id: 'id-$status',
          reference: 'WSN-$status',
          provider: 'paddle',
          status: status,
          amount: 22,
          currency: 'EUR',
          createdAt: le,
          expiresAt: DateTime(2099),
        );

    test('le plus récent dénoué est refusé : sa date', () {
      final le = DateTime(2026, 12, 12);
      expect(
        lastDeclinedOn(<SubscriptionPayment>[
          reglement(PaymentStatus.pending, DateTime(2026, 12, 13)),
          reglement(PaymentStatus.failed, le),
          reglement(PaymentStatus.succeeded, DateTime(2026, 11, 12)),
        ]),
        le,
      );
    });

    test('un règlement réussi après le refus l’efface', () {
      expect(
        lastDeclinedOn(<SubscriptionPayment>[
          reglement(PaymentStatus.succeeded, DateTime(2026, 12, 13)),
          reglement(PaymentStatus.failed, DateTime(2026, 12, 12)),
        ]),
        isNull,
      );
    });

    test('aucun refus, ou rien : rien', () {
      expect(lastDeclinedOn(const <SubscriptionPayment>[]), isNull);
      expect(
        lastDeclinedOn(<SubscriptionPayment>[
          reglement(PaymentStatus.pending, DateTime(2026, 12, 12)),
        ]),
        isNull,
      );
    });
  });
}
