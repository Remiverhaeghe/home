/// Dernier palier de pile annoncé par chaque capteur, rangé dans `piles.json` pour que l'appli et
/// le service d'arrière-plan le partagent. Le palier vient de l'annonce Bluetooth (voir
/// `parseAdvertisementBattery`) : trois niveaux, jamais un pourcentage.
library;

import 'dart:convert';

import 'tp357.dart';

/// Un palier de pile et le moment où il a été vu.
typedef BatteryNote = ({Tp357Battery level, DateTime at});

String batteryNotesJson(Map<String, BatteryNote> pNotes) => jsonEncode({
  for (final vEntry in pNotes.entries)
    vEntry.key: {'niveau': vEntry.value.level.name, 'date': vEntry.value.at.toIso8601String()},
});

/// Relit le fichier ; un fichier abîmé ou une entrée inconnue donne moins de notes, jamais une erreur.
Map<String, BatteryNote> parseBatteryNotes(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return {};
  }
  if (vRoot is! Map<String, dynamic>) {
    return {};
  }
  final rNotes = <String, BatteryNote>{};
  for (final vEntry in vRoot.entries) {
    final vRaw = vEntry.value;
    if (vRaw is! Map<String, dynamic>) {
      continue;
    }
    final vLevel = Tp357Battery.values.where((pLevel) => pLevel.name == vRaw['niveau']).firstOrNull;
    final vAt = DateTime.tryParse('${vRaw['date']}');
    if (vLevel != null && vAt != null) {
      rNotes[vEntry.key] = (level: vLevel, at: vAt);
    }
  }

  return rNotes;
}
