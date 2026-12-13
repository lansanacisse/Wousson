import 'package:flutter/material.dart';

import '../../app/theme/wousson_colors.dart';
import '../../app/theme/wousson_theme.dart';

/// Les rubriques d'un onglet, sous la barre haute : une ligne de libelles,
/// la rubrique choisie soulignee.
///
/// DES LIBELLES ENTIERS, PAS DES SEGMENTS. Un `SegmentedButton` partage la
/// largeur en parts egales et tronque « Créances » a 375 px. Ici chaque
/// rubrique prend la place de son mot, et la ligne defile sur le cote
/// quand elle ne tient pas.
class WoussonSectionBar extends StatelessWidget {
  const WoussonSectionBar({
    required this.labels,
    required this.selected,
    required this.onSelect,
    this.semanticLabel,
    super.key,
  });

  final List<String> labels;

  /// Indice de la rubrique affichee.
  final int selected;

  /// Appele pour une autre rubrique que celle affichee.
  final ValueChanged<int> onSelect;

  /// Ce que la ligne regroupe, pour les lecteurs d'ecran.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge;

    return Semantics(
      container: true,
      label: semanticLabel,
      child: Material(
        color: WoussonColors.white,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: WoussonColors.border)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: WoussonSpacing.sm),
            child: Row(
              children: <Widget>[
                for (var i = 0; i < labels.length; i++)
                  _Section(
                    label: labels[i],
                    style: style,
                    selected: i == selected,
                    onTap: i == selected ? null : () => onSelect(i),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.label,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final TextStyle? style;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? WoussonColors.bluePrimary
        : WoussonColors.textMuted;

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: WoussonTheme.controlHeight,
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: WoussonSpacing.md),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected
                    ? WoussonColors.bluePrimary
                    : Colors.transparent,
                width: WoussonTheme.sectionIndicator,
              ),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: style?.copyWith(
              color: color,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
