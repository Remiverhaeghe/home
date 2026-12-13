import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Saisie du budget prévu d'une pièce ; renvoie le montant (0 pour le retirer), ou rien si on
/// annule.
class SiteBudgetPlannedDialog extends StatefulWidget {
  const SiteBudgetPlannedDialog({super.key, this.current});

  final double? current;

  @override
  State<SiteBudgetPlannedDialog> createState() => _SiteBudgetPlannedDialogState();
}

class _SiteBudgetPlannedDialogState extends State<SiteBudgetPlannedDialog> {
  late final _amount = TextEditingController(
    text: widget.current == null ? '' : widget.current!.toStringAsFixed(0),
  );

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.siteBudgetPlannedSet),
      content: TextField(
        key: const Key('budget-planned-amount'),
        controller: _amount,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: vTexts.siteBudgetPlannedLabel),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        TextButton(
          key: const Key('budget-planned-save'),
          onPressed: () {
            final vValue = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
            if (vValue != null && vValue.isFinite && vValue >= 0) {
              Navigator.pop(pContext, vValue);
            }
          },
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
