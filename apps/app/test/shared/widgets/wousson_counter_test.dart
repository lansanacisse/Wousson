import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/wousson_counter.dart';

/// Une frappe hors bornes n'est jamais corrigee : ni en silence, ni avec un
/// message. Elle reste telle que tapee, le champ dit pourquoi elle est
/// refusee, et l'ecran appelant n'enregistre pas.
void main() {
  Future<List<int>> pump(
    WidgetTester tester, {
    int initial = 1,
    String? aboveMaximumText,
  }) async {
    final received = <int>[];
    var value = initial;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => WoussonCounter(
              value: value,
              minimum: 1,
              maximum: 495,
              step: 10,
              aboveMaximumText: aboveMaximumText,
              onChanged: (v) => setState(() {
                value = v;
                received.add(v);
              }),
            ),
          ),
        ),
      ),
    );
    return received;
  }

  testWidgets('au-dessus du maximum : la saisie reste, et le champ le dit', (
    tester,
  ) async {
    final received = await pump(tester);

    await tester.enterText(find.byType(TextField), '1000');
    await tester.pump();

    expect(received.last, 1000);
    expect(find.widgetWithText(TextField, '1000'), findsOneWidget);
    expect(
      find.text('1000 dépasse le maximum possible ici : 495.'),
      findsOneWidget,
    );
    expect(find.textContaining('Ramené'), findsNothing);
  });

  testWidgets('l’écran peut dire mieux ce que vaut le maximum', (tester) async {
    await pump(tester, aboveMaximumText: 'Effectif dépassé.');

    await tester.enterText(find.byType(TextField), '1000');
    await tester.pump();

    expect(find.text('Effectif dépassé.'), findsOneWidget);
    expect(find.textContaining('maximum possible'), findsNothing);
  });

  testWidgets('sous le minimum : la saisie reste, et le champ le dit', (
    tester,
  ) async {
    final received = await pump(tester);

    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();

    expect(received.last, 0);
    expect(find.widgetWithText(TextField, '0'), findsOneWidget);
    expect(
      find.text('0 est en dessous du minimum possible ici : 1.'),
      findsOneWidget,
    );
  });

  testWidgets('une frappe dans les bornes efface le message', (tester) async {
    await pump(tester);

    await tester.enterText(find.byType(TextField), '1000');
    await tester.pump();
    await tester.enterText(find.byType(TextField), '12');
    await tester.pump();

    expect(find.textContaining('dépasse'), findsNothing);
  });

  testWidgets('la sortie du champ ne change pas la saisie', (tester) async {
    await pump(tester);

    await tester.enterText(find.byType(TextField), '1000');
    await tester.pump();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();

    expect(find.widgetWithText(TextField, '1000'), findsOneWidget);
  });

  testWidgets('les boutons restent bornés : « + » ne passe pas le maximum', (
    tester,
  ) async {
    final received = await pump(tester, initial: 490);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();

    expect(received, isEmpty, reason: '500 dépasserait 495');
  });

  testWidgets('hors bornes, « − » ramène à la borne, champ compris', (
    tester,
  ) async {
    final received = await pump(tester);

    await tester.enterText(find.byType(TextField), '1000');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.remove));
    await tester.pump();

    expect(received.last, 495);
    expect(find.widgetWithText(TextField, '495'), findsOneWidget);
    expect(find.textContaining('dépasse'), findsNothing);
  });

  test('accepts suit les deux bornes', () {
    expect(WoussonCounter.accepts(5, minimum: 1, maximum: 5), isTrue);
    expect(WoussonCounter.accepts(6, minimum: 1, maximum: 5), isFalse);
    expect(WoussonCounter.accepts(0, minimum: 1, maximum: 5), isFalse);
  });
}
