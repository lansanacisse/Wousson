import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../billing/presentation/entry_lock.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'stock_format.dart';

/// Fixer, modifier ou retirer le seuil d'alerte d'un article.
///
/// La feuille ne se ferme qu'une fois le serveur d'accord : reseau coupe,
/// elle reste ouverte et dit que rien n'est enregistre.
class ThresholdSheet extends ConsumerStatefulWidget {
  const ThresholdSheet({required this.farmId, required this.item, super.key});

  final String farmId;
  final InventoryItem item;

  @override
  ConsumerState<ThresholdSheet> createState() => _ThresholdSheetState();
}

class _ThresholdSheetState extends ConsumerState<ThresholdSheet> {
  // Sans separateur de milliers : « 1,250 » anglais se relirait 1,25.
  late final _controller = TextEditingController(
    text: switch (widget.item.reorderThreshold) {
      final t? when t == t.roundToDouble() => '${t.round()}',
      final t? => englishNumbers ? '$t' : '$t'.replaceAll('.', ','),
      null => '',
    },
  );

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Vide : aucun seuil. Illisible ou negatif : [double.nan].
  double? get _value {
    final text = _controller.text.replaceAll(RegExp(r'\s'), '');
    if (text.isEmpty) return null;
    final parsed = double.tryParse(text.replaceAll(',', '.'));
    return parsed == null || parsed < 0 ? double.nan : parsed;
  }

  bool get _invalid => _value?.isNaN ?? false;

  Future<void> _save(double? threshold) async {
    final l = context.l10n;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref
          .read(inventoryRepositoryProvider)
          .updateReorderThreshold(widget.item.id, threshold);
      invalidateStock(ref, widget.farmId);

      if (!mounted) return;
      Navigator.of(
        context,
      ).pop(threshold == null ? l.invThresholdRemoved : l.invThresholdSaved);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: l.invThresholdFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final hadThreshold = widget.item.reorderThreshold != null;

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.invAlertThreshold, style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              widget.item.name,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),
            WoussonTextField.number(
              label: l.invThresholdIn(stockUnitLabel(widget.item.unit, l)),
              helper: l.invThresholdEditHelper,
              controller: _controller,
              decimal: true,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            if (_invalid) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(message: l.invThresholdInvalid),
            ],
            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],
            const SizedBox(height: WoussonSpacing.xl),
            WoussonButton.action(
              label: l.commonSave,
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting || _invalid ? null : () => _save(_value),
            ),
            if (hadThreshold) ...<Widget>[
              const SizedBox(height: WoussonSpacing.sm),
              WoussonButton.secondary(
                label: l.invRemoveThreshold,
                icon: Icons.notifications_off_outlined,
                expanded: true,
                onPressed: _submitting ? null : () => _save(null),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Ouvre le reglage du seuil. Rend le message a afficher, ou rien.
Future<String?> showThresholdSheet(
  BuildContext context, {
  required String farmId,
  required InventoryItem item,
}) {
  if (!entryAllowed(context)) return Future<String?>.value();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ThresholdSheet(farmId: farmId, item: item),
  );
}
