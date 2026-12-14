import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../billing/presentation/entry_lock.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../domain/inventory.dart';
import 'feed_exit_sheet.dart';
import 'inventory_providers.dart';
import 'item_settings_sheet.dart';
import 'movement_sheet.dart';
import 'stock_format.dart';
import 'stock_history.dart';
import 'stock_pagination.dart';

/// Le panneau de droite de la page Stocks.
///
/// Sans article choisi, l'historique de toute la ferme. Avec un article,
/// son niveau, la saisie, ses informations et son historique filtre.
class StockSidePanel extends StatelessWidget {
  const StockSidePanel({
    required this.farmId,
    required this.lines,
    required this.item,
    required this.onClearItem,
    required this.onNewExit,
    super.key,
  });

  final String farmId;
  final List<StockLine> lines;

  /// Article choisi dans l'inventaire. Nul : tous les articles.
  final InventoryItem? item;

  final VoidCallback onClearItem;

  /// Ouvre « + Sortie » d'aliment. Nul sans la permission, ou sans aliment.
  final VoidCallback? onNewExit;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final selected = item;

    return StockCard(
      child: Padding(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (selected != null) ...<Widget>[
              _ItemDetail(farmId: farmId, item: selected, onClear: onClearItem),
              const Divider(height: WoussonSpacing.xl),
              Text(l.stkHistoryTitle, style: theme.textTheme.titleMedium),
            ] else
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          l.stkHistoryTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          l.stkHistorySubtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: WoussonColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onNewExit != null) ...<Widget>[
                    const SizedBox(width: WoussonSpacing.sm),
                    WoussonButton.secondary(
                      label: l.invExit,
                      icon: Icons.add,
                      onPressed: onNewExit,
                    ),
                  ],
                ],
              ),
            const SizedBox(height: WoussonSpacing.md),
            StockHistorySection(farmId: farmId, lines: lines, item: selected),
          ],
        ),
      ),
    );
  }
}

/// En-tete, chiffres, saisie et informations d'un article.
class _ItemDetail extends ConsumerWidget {
  const _ItemDetail({
    required this.farmId,
    required this.item,
    required this.onClear,
  });

  final String farmId;
  final InventoryItem item;
  final VoidCallback onClear;

  Future<void> _edit(BuildContext context, ItemSetting setting) async {
    final message = await showItemSettingSheet(
      context,
      farmId: farmId,
      item: item,
      setting: setting,
    );
    if (message == null || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setActive(
    BuildContext context,
    WidgetRef ref, {
    required bool active,
    required String? remaining,
  }) async {
    if (!entryAllowed(context)) return;
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);

    if (!active) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l.invArchiveTitle(item.name)),
          content: Text(
            remaining == null
                ? l.invArchiveBody
                : '${l.invArchiveBody}\n\n${l.invArchiveRemaining(remaining)}',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l.invArchive),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
    }

    String message;
    try {
      await ref
          .read(inventoryRepositoryProvider)
          .setItemActive(item.id, active: active);
      if (context.mounted) invalidateStock(ref, farmId);
      message = active ? l.invRestoredDone : l.invArchivedDone;
    } on Object catch (error) {
      message = describeFailure(
        error,
        action: active ? l.invRestoreFailedAction : l.invArchiveFailedAction,
      ).message;
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);

    final access = ref.watch(accessProvider);
    final archived = !item.isActive;
    final canWrite = access.can(Permissions.inventoryCreate) && !archived;
    // `inventory_items_update` : la meme permission que la correction d'un
    // mouvement, le bloc `inventory`.
    final canManage = access.can(Permissions.inventoryUpdate);
    final canEdit = canManage && !archived;
    // L'effectif de la categorie nourrie, pas le total.
    final population = ref.watch(farmPopulationProvider(farmId)).value;
    final fed = item.livestockCategory;
    final present = population == null || fed == null
        ? 0
        : population.countOf(fed);

    // Le niveau est relu, pas recu : une saisie le fait bouger ici aussi.
    final line = ref
        .watch(allStockProvider(farmId))
        .value
        ?.where((l) => l.item.id == item.id)
        .firstOrNull;
    final quantity = line?.quantity;
    final low = line?.isBelowThreshold ?? false;
    final autonomy = archived ? null : line?.autonomyInDays(present);
    final unit = stockUnitLabel(item.unit, l);
    final threshold = item.reorderThreshold;
    final ration = item.dailyRationPerHen;
    final isFeed = item.category == InventoryCategory.feed;

    // L'instant de la derniere ecriture : `inventory_levels` ne porte
    // qu'une date nue.
    final last = ref
        .watch(itemMovementsProvider((farmId: farmId, itemId: item.id)))
        .value
        ?.firstOrNull
        ?.createdAt;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Un Wrap : sur telephone, « Tous les articles » passe sous
        // l'etiquette au lieu de deborder.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(
              l.stkSelectedItem,
              style: theme.textTheme.labelMedium?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.close, size: 18),
              label: Text(l.stkAllItems),
            ),
          ],
        ),
        const SizedBox(height: WoussonSpacing.sm),
        Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: WoussonColors.background,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const WoussonIcon(
                WoussonGlyph.stocks,
                size: 22,
                color: WoussonColors.bluePrimary,
              ),
            ),
            const SizedBox(width: WoussonSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: WoussonSpacing.xs),
                  Wrap(
                    spacing: WoussonSpacing.xs,
                    runSpacing: WoussonSpacing.xs,
                    children: <Widget>[
                      WoussonBadge(
                        label: item.category.labelIn(l),
                        tone: WoussonBadgeTone.positive,
                      ),
                      if (archived)
                        WoussonBadge(
                          label: l.invArchived,
                          tone: WoussonBadgeTone.pending,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: WoussonSpacing.lg),

        // `IntrinsicHeight` : dans une liste, la hauteur est infinie et une
        // rangee etiree n'a rien a quoi s'etirer.
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _Figure(
                  label: l.invCurrentStock,
                  // Un stock pas encore lu n'est pas un stock vide.
                  value: quantity == null
                      ? l.invNoEntryYet
                      : formatStockAmount(quantity),
                  unit: quantity == null ? '' : unit,
                  tone: low
                      ? WoussonColors.redAccent
                      : WoussonColors.bluePrimary,
                ),
              ),
              const SizedBox(width: WoussonSpacing.md),
              Expanded(
                child: _Figure(
                  label: l.invAlertThreshold,
                  value: threshold == null
                      ? l.invNone
                      : formatStockAmount(threshold),
                  unit: threshold == null ? '' : unit,
                  tone: WoussonColors.neutralInk,
                  onTap: canEdit
                      ? () => _edit(context, ItemSetting.threshold)
                      : null,
                ),
              ),
            ],
          ),
        ),

        if (autonomy != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.sm),
          Text(
            l.invAutonomy(
              autonomy,
              fed?.countIn(present, l) ?? l.invBirds(formatInteger(present)),
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: autonomy <= 3
                  ? WoussonColors.redAccent
                  : WoussonColors.textMuted,
            ),
          ),
        ],

        if (canWrite) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          _MoveButtons(farmId: farmId, item: item),
        ],

        const Divider(height: WoussonSpacing.xl),
        Text(l.invInformation, style: theme.textTheme.titleMedium),
        const SizedBox(height: WoussonSpacing.sm),
        _InfoRow(label: l.invCategory, value: item.category.labelIn(l)),
        _InfoRow(label: l.invUnit, value: unit),
        _InfoRow(
          label: l.invAlertThreshold,
          value: threshold == null
              ? l.invNone
              : '${formatStockAmount(threshold)} $unit',
        ),
        if (canEdit)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _edit(context, ItemSetting.threshold),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(l.invEditThreshold),
            ),
          ),
        // La ration fait sortir l'aliment a chaque collecte (ADR-047). Elle
        // ne se declarait qu'a la creation de l'article.
        if (isFeed) ...<Widget>[
          _InfoRow(
            label: rationLabel(item, l),
            value: ration == null
                ? l.invNoneFem
                : '${editableNumber(ration)} $unit',
          ),
          if (canEdit)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _edit(context, ItemSetting.ration),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: Text(l.invEditRation),
              ),
            ),
        ],
        _InfoRow(
          label: l.invLastUpdate,
          value: last == null ? l.invNoneFem : formatStockDateTime(last),
        ),
        if (canManage)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _setActive(
                context,
                ref,
                active: archived,
                remaining: quantity == null || quantity == 0
                    ? null
                    : '${formatStockAmount(quantity)} $unit',
              ),
              icon: Icon(
                archived ? Icons.unarchive_outlined : Icons.archive_outlined,
                size: 18,
              ),
              label: Text(archived ? l.invRestore : l.invArchive),
            ),
          ),
      ],
    );
  }
}

/// Entree et Sortie, cote a cote ; l'une sous l'autre quand la largeur
/// ne tient pas deux libelles.
/// LA SORTIE D'UN ALIMENT EST D'ABORD UNE CONSOMMATION. Elle ouvrait la
/// feuille des corrections (perte, ajustement, transfert) : l'essai du
/// 18 novembre n'a trouve aucun moyen de distribuer l'aliment. Elle ouvre
/// desormais la feuille de sortie, aliment deja choisi.
class _MoveButtons extends ConsumerWidget {
  const _MoveButtons({required this.farmId, required this.item});

  final String farmId;
  final InventoryItem item;

  static const double _sideBySide = 360;

  Future<void> _exit(BuildContext context, WidgetRef ref) async {
    if (item.category != InventoryCategory.feed) {
      showMovementSheet(context, farmId: farmId, item: item, entry: false);
      return;
    }
    final lines = ref.read(stockProvider(farmId)).value ?? const <StockLine>[];
    final message = await showFeedExitSheet(
      context,
      farmId: farmId,
      lines: <StockLine>[
        for (final line in lines)
          if (line.item.category == InventoryCategory.feed) line,
      ],
      initialItemId: item.id,
    );
    if (message == null || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final entry = WoussonButton.primary(
      label: l.invEntry,
      icon: Icons.arrow_downward,
      expanded: true,
      onPressed: () =>
          showMovementSheet(context, farmId: farmId, item: item, entry: true),
    );
    final exit = WoussonButton.secondary(
      label: l.invExit,
      icon: Icons.arrow_upward,
      expanded: true,
      onPressed: () => _exit(context, ref),
    );

    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth >= _sideBySide
          ? Row(
              children: <Widget>[
                Expanded(child: entry),
                const SizedBox(width: WoussonSpacing.md),
                Expanded(child: exit),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                entry,
                const SizedBox(height: WoussonSpacing.sm),
                exit,
              ],
            ),
    );
  }
}

/// Un chiffre encadre, avec son libelle et son unite.
class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.unit,
    required this.tone,
    this.onTap,
  });

  final String label;
  final String value;
  final String unit;
  final Color tone;

  /// Nul : le chiffre se lit seulement.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final figure = Container(
      padding: const EdgeInsets.all(WoussonSpacing.md),
      decoration: BoxDecoration(
        color: WoussonColors.white,
        borderRadius: WoussonRadius.cardBorder,
        border: Border.all(color: WoussonColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          const SizedBox(height: WoussonSpacing.xs),
          // Reduit plutot que coupe : deux tuiles cote a cote sur telephone
          // ne laissent pas la place d'« Aucune entrée ».
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: value,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: tone,
                    ),
                  ),
                  if (unit.isNotEmpty)
                    TextSpan(
                      text: ' $unit',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: WoussonColors.textMuted,
                      ),
                    ),
                ],
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );

    final tap = onTap;
    if (tap == null) return figure;
    return Material(
      color: WoussonColors.white,
      borderRadius: WoussonRadius.cardBorder,
      child: InkWell(
        onTap: tap,
        borderRadius: WoussonRadius.cardBorder,
        child: figure,
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ),
          const SizedBox(width: WoussonSpacing.sm),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
