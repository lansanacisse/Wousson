import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/l10n.dart';
import '../../features/insights/presentation/insights_providers.dart';
import '../../shared/widgets/wousson_section_bar.dart';
import '../providers.dart';
import 'navigation_layout.dart';

/// Les rubriques de l'onglet courant : Ventes, Dépenses, Créances, Marges
/// sous Argent (ADR-062). Rien quand l'ecran n'en a pas.
///
/// LA PERIODE SUIT D'UNE RUBRIQUE A L'AUTRE. Changer de rubrique ne change
/// pas de question : les ventes de novembre menent aux depenses de
/// novembre. Ailleurs, changer d'ecran revient au mois en cours.
class TabSectionBar extends ConsumerWidget {
  const TabSectionBar({required this.currentPath, super.key});

  final String currentPath;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sections = sectionsFor(ref.watch(accessProvider), currentPath);
    if (sections.isEmpty) return const SizedBox.shrink();

    final here = sections.indexWhere(
      (route) =>
          currentPath == route.path || currentPath.startsWith('${route.path}/'),
    );

    return WoussonSectionBar(
      labels: <String>[
        for (final route in sections) route.title.of(context.l10n),
      ],
      selected: here,
      semanticLabel: context.l10n.navTabSections,
      onSelect: (index) {
        final period = ref.read(selectedPeriodProvider.notifier);
        period.carry(ref.read(selectedPeriodProvider));
        context.go(sections[index].path);
      },
    );
  }
}
