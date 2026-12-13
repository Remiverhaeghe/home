import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Demande l'objectif de dépense de la saison, en euros. Renvoie le montant saisi, 0 pour retirer
/// l'objectif, null si l'utilisateur renonce ou saisit autre chose qu'un nombre.
Future<double?> askHeatingGoal(BuildContext pContext, double? pCurrent) => showDialog<double>(
  context: pContext,
  builder: (_) => _GoalDialog(initial: pCurrent == null ? '' : pCurrent.toStringAsFixed(0)),
);

class _GoalDialog extends StatefulWidget {
  const _GoalDialog({required this.initial});

  final String initial;

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.moreGoalTitle),
      content: TextField(
        key: const Key('goal-field'),
        controller: _controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: vTexts.moreGoalField),
      ),
      actions: [
        TextButton(
          key: const Key('goal-clear'),
          onPressed: () => Navigator.pop(pContext, 0.0),
          child: ActionLabel(Icons.delete_outline, vTexts.moreGoalClear),
        ),
        FilledButton(
          key: const Key('goal-save'),
          onPressed: () => Navigator.pop(
            pContext,
            double.tryParse(_controller.text.trim().replaceAll(',', '.')),
          ),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
