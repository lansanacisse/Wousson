import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/shared/widgets/wousson_text_field.dart';

/// Une consigne ou un refus se lit en entier sur un téléphone.
void main() {
  const long =
      'Il reste un montant à régler : choisissez ou créez la fiche du client.';

  for (final (name, helper, error) in <(String, String?, String?)>[
    ('l’aide', long, null),
    ('l’erreur', null, long),
  ]) {
    testWidgets('$name d’un champ étroit n’est pas coupée', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: WoussonTheme.light,
          home: Scaffold(
            body: SizedBox(
              // La police de test est carree, environ deux fois plus large
              // qu'une vraie : 420 ici vaut un champ de telephone.
              width: 420,
              child: WoussonTextField(
                label: 'Client',
                helper: helper,
                errorText: error,
                controller: controller,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final text = tester.renderObject<RenderParagraph>(find.text(long));
      expect(text.didExceedMaxLines, isFalse);
    });
  }
}
