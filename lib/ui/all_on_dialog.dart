import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/onecta_account.dart';
import 'units_scope.dart';

/// « Tout mettre en marche » : consigne des clims, réglable au demi-degré, gardée pour la fois
/// suivante. Renvoie la consigne choisie, null si l'utilisateur renonce.
class AllOnDialog extends StatefulWidget {
  const AllOnDialog({super.key, required this.initial});

  final double initial;

  @override
  State<AllOnDialog> createState() => _AllOnDialogState();
}

class _AllOnDialogState extends State<AllOnDialog> {
  late double _value = widget.initial;

  void _step(double pDelta) =>
      setState(() => _value = (_value + pDelta).clamp(quickSetpointMin, quickSetpointMax));

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.dashQuickAllOn),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(vTexts.dashQuickAllOnHint),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                key: const Key('all-on-lower'),
                tooltip: vTexts.acLower,
                icon: const Icon(Icons.remove),
                onPressed: _value <= quickSetpointMin ? null : () => _step(-0.5),
              ),
              Text(
                UnitsScope.of(pContext).temp(_value),
                key: const Key('all-on-value'),
                style: Theme.of(pContext).textTheme.headlineSmall,
              ),
              IconButton(
                key: const Key('all-on-raise'),
                tooltip: vTexts.acRaise,
                icon: const Icon(Icons.add),
                onPressed: _value >= quickSetpointMax ? null : () => _step(0.5),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(pContext).pop(),
          child: Text(MaterialLocalizations.of(pContext).cancelButtonLabel),
        ),
        FilledButton(
          key: const Key('all-on-go'),
          onPressed: () => Navigator.of(pContext).pop(_value),
          child: Text(vTexts.dashQuickAllOnGo),
        ),
      ],
    );
  }
}
