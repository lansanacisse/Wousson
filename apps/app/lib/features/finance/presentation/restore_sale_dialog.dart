import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../contacts/domain/contact.dart';
import '../../contacts/presentation/contact_field.dart';
import '../domain/finance.dart';

/// Demande confirmation avant de rétablir [sale].
///
/// Une vente rétablie revient sans ses règlements : elle redevient une
/// créance, qui nomme son client (ADR-049). Sans fiche, on la choisit ici.
///
/// Rend `null` si le geste est abandonné, sinon la fiche à rattacher
/// (`contact` nul quand la vente en a déjà une).
Future<({Contact? contact})?> showRestoreSaleDialog(
  BuildContext context,
  Sale sale,
) {
  return showDialog<({Contact? contact})>(
    context: context,
    builder: (_) => _RestoreSaleDialog(sale: sale),
  );
}

class _RestoreSaleDialog extends ConsumerStatefulWidget {
  const _RestoreSaleDialog({required this.sale});

  final Sale sale;

  @override
  ConsumerState<_RestoreSaleDialog> createState() => _RestoreSaleDialogState();
}

class _RestoreSaleDialogState extends ConsumerState<_RestoreSaleDialog> {
  late final _nameController = TextEditingController(
    text: widget.sale.customerName ?? '',
  );
  Contact? _contact;

  bool get _needsContact => widget.sale.restoresAsUnnamedCredit;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;

    return AlertDialog(
      scrollable: true,
      title: Text(l.finRestoreSaleQuestion),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(l.finRestoreSaleExplanation),
            if (_needsContact) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              Text(l.finRestoreSaleNeedsContact),
              const SizedBox(height: WoussonSpacing.lg),
              ContactField(
                role: ContactRole.customer,
                label: l.finCustomer,
                selected: _contact,
                nameController: _nameController,
                onSelected: (contact) => setState(() => _contact = contact),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.finGoBack),
        ),
        FilledButton(
          onPressed: _needsContact && _contact == null
              ? null
              : () => Navigator.of(context).pop((contact: _contact)),
          child: Text(l.finRestore),
        ),
      ],
    );
  }
}
