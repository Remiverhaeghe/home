import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/site_budget.dart';

/// Saisie d'une dépense de chantier ; renvoie l'objet, le montant et la nature, ou rien si on annule.
class SiteBudgetDialog extends StatefulWidget {
  const SiteBudgetDialog({super.key});

  @override
  State<SiteBudgetDialog> createState() => _SiteBudgetDialogState();
}

class _SiteBudgetDialogState extends State<SiteBudgetDialog> {
  final _label = TextEditingController();
  final _amount = TextEditingController();
  var _kind = ExpenseKind.other;

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.siteBudgetAdd),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('budget-label'),
            controller: _label,
            autofocus: true,
            decoration: InputDecoration(labelText: vTexts.siteBudgetLabel),
          ),
          TextField(
            key: const Key('budget-amount'),
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: vTexts.siteBudgetAmount),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ExpenseKind>(
            key: const Key('budget-kind'),
            initialValue: _kind,
            decoration: InputDecoration(labelText: vTexts.siteBudgetKind),
            items: [
              for (final vKind in ExpenseKind.values)
                DropdownMenuItem(value: vKind, child: Text(expenseKindName(vTexts, vKind))),
            ],
            onChanged: (pKind) => setState(() => _kind = pKind ?? _kind),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(pContext), child: Text(vTexts.cancel)),
        TextButton(
          key: const Key('budget-save'),
          onPressed: () {
            final vValue = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
            if (_label.text.trim().isNotEmpty && vValue != null && vValue > 0 && vValue.isFinite) {
              Navigator.pop(pContext, (label: _label.text.trim(), amount: vValue, kind: _kind));
            }
          },
          child: Text(vTexts.save),
        ),
      ],
    );
  }
}

/// Nom affiché d'une nature de dépense.
String expenseKindName(AppLocalizations pTexts, ExpenseKind pKind) => switch (pKind) {
  ExpenseKind.materials => pTexts.siteBudgetKindMaterials,
  ExpenseKind.labour => pTexts.siteBudgetKindLabour,
  ExpenseKind.other => pTexts.siteBudgetKindOther,
};
