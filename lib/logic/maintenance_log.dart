/// Carnet d'entretien : chaque entretien fait est noté avec sa date, en plus du rappel qui repart.
library;

import 'dart:convert';

/// Nombre maximum d'entrées gardées ; les plus anciennes partent d'abord.
const maintenanceLogMax = 300;

class MaintenanceEntry {
  const MaintenanceEntry({required this.name, required this.at});

  final String name;
  final DateTime at;
}

/// Ajoute une entrée en tête (la plus récente d'abord) et garde les [maintenanceLogMax] dernières.
List<MaintenanceEntry> addMaintenance(List<MaintenanceEntry> pLog, MaintenanceEntry pEntry) =>
    [pEntry, ...pLog].take(maintenanceLogMax).toList();

/// Intervalle moyen réel entre les entretiens de [pName], en jours ; null avec moins de deux entrées.
double? actualInterval(List<MaintenanceEntry> pLog, String pName) {
  final vDates = [
    for (final vEntry in pLog)
      if (vEntry.name == pName) vEntry.at,
  ]..sort();
  if (vDates.length < 2) {
    return null;
  }

  return vDates.last.difference(vDates.first).inHours / 24 / (vDates.length - 1);
}

String maintenanceLogJson(List<MaintenanceEntry> pLog) => jsonEncode([
  for (final vEntry in pLog) {'nom': vEntry.name, 'le': vEntry.at.toIso8601String()},
]);

/// Relit le carnet, de la plus récente à la plus ancienne ; une entrée abîmée est ignorée, un
/// fichier illisible donne un carnet vide.
List<MaintenanceEntry> parseMaintenanceLog(String pText) {
  final rLog = <MaintenanceEntry>[];
  try {
    for (final vItem in jsonDecode(pText) as List<dynamic>) {
      if (vItem is! Map<String, dynamic>) {
        continue;
      }
      final vJson = vItem;
      final vName = vJson['nom'];
      final vAt = DateTime.tryParse('${vJson['le']}');
      if (vName is String && vName.trim().isNotEmpty && vAt != null) {
        rLog.add(MaintenanceEntry(name: vName, at: vAt));
      }
    }
  } on Object {
    return [];
  }
  rLog.sort((pA, pB) => pB.at.compareTo(pA.at));

  return rLog.take(maintenanceLogMax).toList();
}
