import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Un oeuf casse porte le meme mot partout : l'ecran du jour disait
/// « perdus », la saisie et l'historique « cassés ».
void main() {
  test('cassés, au singulier comme au pluriel', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(fr.prodBrokenCount(1), '1 cassé');
    expect(fr.prodBrokenCount(12), '12 cassés');
    expect(fr.prodBrokenSuffix(1), ', 1 cassé');

    final en = lookupAppLocalizations(const Locale('en'));
    expect(en.prodBrokenCount(12), '12 broken');
  });
}
