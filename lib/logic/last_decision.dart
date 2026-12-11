/// Dernière commande du plan pour une clim, relue dans l'historique : ce que le plan a fait, quand,
/// et pourquoi, sans ouvrir les journaux.
library;

import 'command_history.dart';

/// Dernière décision du plan sur la clim connue sous un des [pNames] (son nom pour le cloud,
/// l'adresse masquée pour le réseau de la maison). Le texte garde le réglage et la raison.
({DateTime at, String text})? lastPlanDecision(List<CommandEntry> pHistory, Set<String> pNames) {
  ({DateTime at, String text})? rLast;
  for (final vEntry in pHistory) {
    if (vEntry.source != CommandSource.plan || vEntry.kind != CommandKind.ac) {
      continue;
    }
    for (final vName in pNames) {
      final vPrefix = 'clim $vName : ';
      if (!vEntry.text.startsWith(vPrefix)) {
        continue;
      }
      if (rLast == null || vEntry.at.isAfter(rLast.at)) {
        rLast = (at: vEntry.at, text: vEntry.text.substring(vPrefix.length));
      }
    }
  }

  return rLast;
}
