import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Rappel en tête de liste : des capteurs récents ne sont pas encore rangés dans une pièce.
class FreshSensorsCard extends StatelessWidget {
  const FreshSensorsCard({super.key, required this.count, required this.onShow});

  final int count;
  final VoidCallback onShow;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Card(
      key: const Key('fresh-sensors'),
      child: ListTile(
        leading: const Icon(Icons.fiber_new_outlined),
        title: Text(vTexts.listFreshNotice(count)),
        trailing: TextButton(
          key: const Key('fresh-show'),
          onPressed: onShow,
          child: ActionLabel(Icons.visibility_outlined, vTexts.listFreshShow),
        ),
      ),
    );
  }
}
