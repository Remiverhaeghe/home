import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/plan_pause.dart';
import '../state/plan_controller.dart';

/// Feuille du bas où l'on choisit combien de temps le plan laisse la main : 3 h, 8 h ou jusqu'à
/// demain matin. Renvoie la fin de pause choisie, null si l'on ferme sans choisir.
Future<DateTime?> pickPlanPause(BuildContext pContext, DateTime pNow) {
  final vTexts = AppLocalizations.of(pContext);

  return showModalBottomSheet<DateTime>(
    context: pContext,
    showDragHandle: true,
    builder: (pSheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final vHours in pauseHoursChoices)
            ListTile(
              key: Key('plan-pause-$vHours'),
              leading: const Icon(Icons.pause_circle_outline),
              title: Text(vTexts.planPauseHours(vHours)),
              onTap: () => Navigator.of(pSheet).pop(pNow.add(Duration(hours: vHours))),
            ),
          ListTile(
            key: const Key('plan-pause-tomorrow'),
            leading: const Icon(Icons.bedtime_outlined),
            title: Text(vTexts.planPauseTomorrow),
            onTap: () => Navigator.of(pSheet).pop(tomorrowMorning(pNow)),
          ),
        ],
      ),
    ),
  );
}

/// Met le plan en pause après le choix de l'utilisateur, ou lui rend la main s'il est déjà en pause.
Future<void> togglePlanPause(BuildContext pContext, PlanController pPlan, DateTime pNow) async {
  if (pPlan.isPaused(pNow)) {
    await pPlan.resumePlan();

    return;
  }
  final vUntil = await pickPlanPause(pContext, pNow);
  if (vUntil != null) {
    await pPlan.pausePlan(vUntil);
  }
}
