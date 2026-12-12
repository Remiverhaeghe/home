/// Changements de palier de pile de chaque capteur, pour estimer combien de temps un palier dure.
/// Le palier vient de l'annonce Bluetooth : seule la valeur « pleine » est confirmée sur des
/// capteurs réels, l'estimation ne vaut donc qu'après une baisse observée.
library;

import 'dart:convert';

import 'tp357.dart';

/// Un palier vu pour la première fois (ou revenu après un autre).
typedef BatteryStep = ({Tp357Battery level, DateTime at});

/// Plafond de changements gardés par capteur.
const batteryMaxSteps = 50;

/// Ajoute un changement seulement si le palier diffère du dernier connu.
List<BatteryStep> addBatteryStep(List<BatteryStep> pSteps, BatteryStep pNew) {
  if (pSteps.isNotEmpty && pSteps.last.level == pNew.level) {
    return pSteps;
  }
  final rSteps = [...pSteps, pNew];

  return rSteps.length > batteryMaxSteps ? rSteps.sublist(rSteps.length - batteryMaxSteps) : rSteps;
}

/// Ce qu'on peut dire de la pile d'un capteur.
typedef BatteryOutlook = ({
  /// Depuis quand le palier actuel est vu ; null sans changement noté.
  DateTime? since,

  /// Durée du palier précédent, quand une baisse a été observée.
  Duration? previousStage,

  /// Reste estimé au palier actuel, d'après la durée du précédent ; null tant qu'aucune baisse n'a
  /// été observée ou que le palier actuel est déjà plus long que le précédent.
  Duration? estimatedLeft,
});

BatteryOutlook batteryOutlook(List<BatteryStep> pSteps, DateTime pNow) {
  if (pSteps.isEmpty) {
    return (since: null, previousStage: null, estimatedLeft: null);
  }
  final vLast = pSteps.last;
  if (pSteps.length < 2) {
    return (since: vLast.at, previousStage: null, estimatedLeft: null);
  }
  final vBefore = pSteps[pSteps.length - 2];
  // Les paliers vont de faible (0) à pleine (2) : un palier qui monte veut dire pile changée.
  if (vLast.level.index >= vBefore.level.index) {
    return (since: vLast.at, previousStage: null, estimatedLeft: null);
  }
  final vStage = vLast.at.difference(vBefore.at);
  final vLeft = vStage - pNow.difference(vLast.at);

  return (
    since: vLast.at,
    previousStage: vStage,
    estimatedLeft: vLeft.isNegative ? null : vLeft,
  );
}

String batteryHistoryJson(Map<String, List<BatteryStep>> pHistory) => jsonEncode({
  for (final vEntry in pHistory.entries)
    vEntry.key: [
      for (final vStep in vEntry.value) [vStep.level.name, vStep.at.toIso8601String()],
    ],
});

Map<String, List<BatteryStep>> parseBatteryHistory(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return {};
  }
  if (vRoot is! Map<String, dynamic>) {
    return {};
  }
  final rHistory = <String, List<BatteryStep>>{};
  for (final vEntry in vRoot.entries) {
    final vRaw = vEntry.value;
    if (vRaw is! List<dynamic>) {
      continue;
    }
    final vSteps = <BatteryStep>[];
    for (final vItem in vRaw) {
      if (vItem is List<dynamic> && vItem.length == 2) {
        final vLevel = Tp357Battery.values.where((pLevel) => pLevel.name == vItem[0]).firstOrNull;
        final vAt = DateTime.tryParse('${vItem[1]}');
        if (vLevel != null && vAt != null) {
          vSteps.add((level: vLevel, at: vAt));
        }
      }
    }
    rHistory[vEntry.key] = vSteps;
  }

  return rHistory;
}
