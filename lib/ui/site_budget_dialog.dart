import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/site_budget.dart';
import '../storage/quote_files.dart';
import 'action_label.dart';

/// Ce que renvoie la saisie d'une dépense : l'objet, le montant, la nature et le devis joint.
typedef BudgetEntry = ({String label, double amount, ExpenseKind kind, String? quote});

/// Saisie d'une dépense de chantier ; renvoie l'objet, le montant, la nature et le devis joint, ou
/// rien si on annule.
class SiteBudgetDialog extends StatefulWidget {
  const SiteBudgetDialog({super.key, this.quotes});

  /// Devis joints aux dépenses ; sans lui, le dialogue n'offre pas de pièce jointe.
  final QuoteFiles? quotes;

  @override
  State<SiteBudgetDialog> createState() => _SiteBudgetDialogState();
}

class _SiteBudgetDialogState extends State<SiteBudgetDialog> {
  final _label = TextEditingController();
  final _amount = TextEditingController();
  var _kind = ExpenseKind.other;
  String? _quote;
  var _saved = false;

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final vName = await widget.quotes!.attach();
    if (vName == null || !mounted) {
      return;
    }
    await _dropQuote();
    setState(() => _quote = vName);
  }

  /// Efface le devis en cours : un devis joint puis abandonné ne doit pas rester sur le téléphone.
  Future<void> _dropQuote() async {
    final vOld = _quote;
    if (vOld != null) {
      await widget.quotes!.delete(vOld);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vQuotes = widget.quotes;

    return PopScope(
      onPopInvokedWithResult: (pDidPop, pResult) {
        if (pDidPop && !_saved) {
          _dropQuote();
        }
      },
      child: _dialog(pContext, vTexts, vQuotes),
    );
  }

  Widget _dialog(BuildContext pContext, AppLocalizations vTexts, QuoteFiles? vQuotes) {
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
          if (vQuotes != null)
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  key: const Key('budget-quote'),
                  onPressed: _attach,
                  icon: const Icon(Icons.attach_file),
                  label: Text(vTexts.siteBudgetQuoteAttach),
                ),
                if (_quote != null) ...[
                  Text(vTexts.siteBudgetQuoteAttached, key: const Key('budget-quote-attached')),
                  TextButton(
                    key: const Key('budget-quote-remove'),
                    onPressed: () async {
                      await _dropQuote();
                      setState(() => _quote = null);
                    },
                    child: ActionLabel(Icons.delete_outline, vTexts.siteBudgetQuoteRemove),
                  ),
                ],
              ],
            ),
        ],
      ),
      actions: [
        TextButton(
          key: const Key('budget-cancel'),
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        TextButton(
          key: const Key('budget-save'),
          onPressed: () {
            final vValue = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
            if (_label.text.trim().isNotEmpty && vValue != null && vValue > 0 && vValue.isFinite) {
              _saved = true;
              Navigator.pop(pContext, (
                label: _label.text.trim(),
                amount: vValue,
                kind: _kind,
                quote: _quote,
              ));
            }
          },
          child: ActionLabel(Icons.check, vTexts.save),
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
