import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_counter.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../finance/domain/period_closure.dart';
import '../../finance/presentation/finance_providers.dart';
import '../data/collections_repository.dart';
import '../domain/egg_collection.dart';
import 'collection_labels.dart';
import 'collection_providers.dart';

/// Correction d'une collecte deja enregistree.
///
/// LES COMPTEURS PARTENT DE LA VALEUR SAISIE, pas de zero. On corrige une
/// erreur de comptage, 14 alveoles au lieu de 15, on ne resaisit pas
/// la journee. Repartir de zero l'obligerait a tout recompter de tete et
/// produirait une seconde erreur pour en corriger une premiere.
///
/// L'effacement d'une collecte qui n'aurait pas du exister est a cote,
/// sur la ligne de l'historique (ADR-028).
class CorrectCollectionSheet extends ConsumerStatefulWidget {
  const CorrectCollectionSheet({
    required this.collection,
    required this.farmId,
    super.key,
  });

  final EggCollection collection;
  final String farmId;

  @override
  ConsumerState<CorrectCollectionSheet> createState() =>
      _CorrectCollectionSheetState();
}

class _CorrectCollectionSheetState
    extends ConsumerState<CorrectCollectionSheet> {
  late int _trays = widget.collection.trays;
  late int _units = widget.collection.units;
  late int _broken = widget.collection.broken;

  /// Une collecte saisie au mauvais jour se deplace : l'effacer pour la
  /// resaisir perdait son auteur et son heure.
  late DateTime _day = widget.collection.collectionDate;

  bool _submitting = false;
  String? _error;

  int get _total => _trays * 30 + _units;

  /// Un compteur hors bornes garde ce qui a ete tape et le dit : on
  /// n'enregistre pas tant qu'il ne le dit plus.
  bool get _withinBounds =>
      WoussonCounter.accepts(_trays) &&
      WoussonCounter.accepts(_units, maximum: 29) &&
      WoussonCounter.accepts(_broken, maximum: _total);

  bool get _moved =>
      !DateUtils.isSameDay(_day, widget.collection.collectionDate);

  bool get _changed =>
      _moved ||
      _trays != widget.collection.trays ||
      _units != widget.collection.units ||
      _broken != widget.collection.broken;

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref
          .read(collectionsRepositoryProvider)
          .correct(
            widget.collection,
            trays: _trays,
            units: _units,
            broken: _broken,
            day: _moved ? _day : null,
          );

      invalidateCollections(ref, widget.farmId);

      if (!mounted) return;
      Navigator.of(context).pop();
    } on CollectionAlreadyRecorded catch (conflict) {
      // Un autre appareil a pris ce jour entre la lecture et l'envoi.
      if (!mounted) return;
      ref.invalidate(recentCollectionsProvider(widget.farmId));
      setState(() {
        _submitting = false;
        _error = _takenMessage(conflict.existing);
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.prodCorrectionFailedAction,
        ).message;
      });
    }
  }

  String _takenMessage(EggCollection? existing) => existing == null
      ? context.l10n.prodAlreadyThatDayNoCount
      : context.l10n.prodAlreadyThatDay(existing.totalEggs);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = widget.collection.collectionDate;

    // Ce que le serveur refuserait se dit avant l'envoi : le jour deja
    // compte, et le mois clos.
    final target = _moved
        ? ref.watch(collectionOnDayProvider(CollectionDay(widget.farmId, _day)))
        : null;
    final taken = target?.value;
    final monthClosed =
        _moved &&
        ref.watch(closureCalendarProvider(widget.farmId)).isClosed(_day);

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      // LE BOUTON NE DEFILE PAS, comme dans la feuille de collecte : dans une
      // fenetre basse, il fallait faire defiler pour le trouver.
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    context.l10n.prodCorrectTitle(shortDate(date)),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: WoussonSpacing.xs),
                  Text(
                    context.l10n.prodCorrectHint(widget.collection.totalEggs),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: WoussonSpacing.md),

                  WoussonDateField(
                    label: context.l10n.prodCollectionDay,
                    value: _day,
                    enabled: !_submitting,
                    onPicked: (day) => setState(() {
                      _day = day;
                      _error = null;
                    }),
                  ),
                  if (monthClosed)
                    WoussonNotification(
                      title: context.l10n.prodMonthClosedTitle(
                        formatMonth(_day),
                      ),
                      message: context.l10n.prodMonthClosedMessage,
                    )
                  else if (taken != null)
                    WoussonNotification.error(message: _takenMessage(taken))
                  else if (_moved)
                    Text(
                      context.l10n.prodMoveHint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: WoussonColors.textMuted,
                      ),
                    ),
                  const SizedBox(height: WoussonSpacing.lg),

                  WoussonCounter(
                    label: context.l10n.prodTraysOf30,
                    value: _trays,
                    enabled: !_submitting,
                    onChanged: (v) => setState(() => _trays = v),
                  ),
                  const SizedBox(height: WoussonSpacing.lg),
                  WoussonCounter(
                    label: context.l10n.prodLooseEggs,
                    value: _units,
                    maximum: 29,
                    enabled: !_submitting,
                    onChanged: (v) => setState(() => _units = v),
                  ),
                  const SizedBox(height: WoussonSpacing.lg),

                  WoussonCounter(
                    label: context.l10n.prodBroken,
                    value: _broken,
                    size: WoussonCounterSize.compact,
                    maximum: _total,
                    enabled: !_submitting,
                    onChanged: (v) => setState(() => _broken = v),
                  ),

                  const SizedBox(height: WoussonSpacing.md),
                  Text(
                    context.l10n.prodNewTotal(_total),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: WoussonColors.bluePrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonNotification.error(
              message: _error!,
              onDismiss: () => setState(() => _error = null),
            ),
          ],

          const SizedBox(height: WoussonSpacing.xl),
          WoussonButton.primary(
            label: context.l10n.prodSaveCorrection,
            expanded: true,
            loading: _submitting,
            // Inerte tant que rien n'a bouge : reecrire les memes chiffres
            // n'est pas une correction, et l'ecriture porterait un
            // horodatage qui laisserait croire a une reprise.
            onPressed:
                _submitting ||
                    !_changed ||
                    _total == 0 ||
                    !_withinBounds ||
                    monthClosed ||
                    taken != null ||
                    (target?.isLoading ?? false)
                ? null
                : _submit,
          ),
        ],
      ),
    );
  }
}
