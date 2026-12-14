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
import '../../livestock/domain/livestock_category.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'stock_format.dart';

/// Un reglage chiffre d'un article, que la fiche fixe, modifie ou retire.
enum ItemSetting {
  threshold,
  ration;

  double? of(InventoryItem item) => switch (this) {
    ItemSetting.threshold => item.reorderThreshold,
    ItemSetting.ration => item.dailyRationPerHen,
  };

  String titleIn(AppLocalizations l, InventoryItem item) => switch (this) {
    ItemSetting.threshold => l.invAlertThreshold,
    ItemSetting.ration => rationLabel(item, l),
  };

  String fieldIn(AppLocalizations l, InventoryItem item) {
    final unit = stockUnitLabel(item.unit, l);
    return switch (this) {
      ItemSetting.threshold => l.invThresholdIn(unit),
      ItemSetting.ration => l.invRationIn(unit),
    };
  }

  String helperIn(AppLocalizations l) => switch (this) {
    ItemSetting.threshold => l.invThresholdEditHelper,
    ItemSetting.ration => l.invRationEditHelper,
  };

  String invalidIn(AppLocalizations l) => switch (this) {
    ItemSetting.threshold => l.invThresholdInvalid,
    ItemSetting.ration => l.invRationInvalid,
  };

  String removeIn(AppLocalizations l) => switch (this) {
    ItemSetting.threshold => l.invRemoveThreshold,
    ItemSetting.ration => l.invRemoveRation,
  };

  String failedIn(AppLocalizations l) => switch (this) {
    ItemSetting.threshold => l.invThresholdFailedAction,
    ItemSetting.ration => l.invRationFailedAction,
  };

  String doneIn(AppLocalizations l, {required bool removed}) => switch (this) {
    ItemSetting.threshold =>
      removed ? l.invThresholdRemoved : l.invThresholdSaved,
    ItemSetting.ration => removed ? l.invRationRemoved : l.invRationSaved,
  };

  /// Un seuil nul se comprend ; une ration nulle n'en est pas une, et la
  /// base la refuse. A quatre decimales, comme la colonne.
  bool accepts(double value) => switch (this) {
    ItemSetting.threshold => value >= 0,
    ItemSetting.ration => value >= 0.0001,
  };
}

/// « Ration par pondeuse et par jour ».
String rationLabel(InventoryItem item, AppLocalizations l) => l.invRationPerDay(
  (item.livestockCategory ?? LivestockCategory.layer).oneIn(l),
);

/// Le nombre tel qu'il se retape : « 0,045 ». Sans separateur de milliers :
/// « 1,250 » anglais se relirait 1,25.
String editableNumber(double value) => value == value.roundToDouble()
    ? '${value.round()}'
    : englishNumbers
    ? '$value'
    : '$value'.replaceAll('.', ',');

/// Fixer, modifier ou retirer un reglage d'un article.
///
/// La feuille ne se ferme qu'une fois le serveur d'accord : reseau coupe,
/// elle reste ouverte et dit que rien n'est enregistre.
class ItemSettingSheet extends ConsumerStatefulWidget {
  const ItemSettingSheet({
    required this.farmId,
    required this.item,
    required this.setting,
    super.key,
  });

  final String farmId;
  final InventoryItem item;
  final ItemSetting setting;

  @override
  ConsumerState<ItemSettingSheet> createState() => _ItemSettingSheetState();
}

class _ItemSettingSheetState extends ConsumerState<ItemSettingSheet> {
  late final _controller = TextEditingController(
    text: switch (widget.setting.of(widget.item)) {
      final value? => editableNumber(value),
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

  /// Vide : aucun reglage. Illisible ou hors bornes : [double.nan].
  double? get _value {
    final text = _controller.text.replaceAll(RegExp(r'\s'), '');
    if (text.isEmpty) return null;
    final parsed = double.tryParse(text.replaceAll(',', '.'));
    return parsed == null || !widget.setting.accepts(parsed)
        ? double.nan
        : parsed;
  }

  bool get _invalid => _value?.isNaN ?? false;

  Future<void> _save(double? value) async {
    final l = context.l10n;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final repository = ref.read(inventoryRepositoryProvider);
      await switch (widget.setting) {
        ItemSetting.threshold => repository.updateReorderThreshold(
          widget.item.id,
          value,
        ),
        ItemSetting.ration => repository.updateDailyRation(
          widget.item.id,
          value,
        ),
      };
      invalidateStock(ref, widget.farmId);

      if (!mounted) return;
      Navigator.of(
        context,
      ).pop(widget.setting.doneIn(l, removed: value == null));
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: widget.setting.failedIn(l),
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final setting = widget.setting;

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
            Text(
              setting.titleIn(l, widget.item),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              widget.item.name,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),
            WoussonTextField.number(
              label: setting.fieldIn(l, widget.item),
              helper: setting.helperIn(l),
              controller: _controller,
              decimal: true,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            if (_invalid) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(message: setting.invalidIn(l)),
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
            if (setting.of(widget.item) != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.sm),
              WoussonButton.secondary(
                label: setting.removeIn(l),
                icon: Icons.close,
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

/// Ouvre un reglage. Rend le message a afficher, ou rien.
Future<String?> showItemSettingSheet(
  BuildContext context, {
  required String farmId,
  required InventoryItem item,
  required ItemSetting setting,
}) {
  if (!entryAllowed(context)) return Future<String?>.value();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) =>
        ItemSettingSheet(farmId: farmId, item: item, setting: setting),
  );
}
