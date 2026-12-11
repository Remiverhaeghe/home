/// Dernière décision du plan pour chaque pièce, rangée dans `widget.json` pour le widget d'une pièce.
library;

import 'ac_units.dart';
import 'command_history.dart';
import 'host_mask.dart';
import 'last_decision.dart';
import 'rooms.dart';

/// Longueur au-delà de laquelle la ligne du widget est coupée : le widget est petit.
const widgetDecisionMax = 70;

/// Pour chaque pièce, la décision la plus récente du plan sur une des climatisations dont le
/// capteur est dans la pièce. La clé est le nom de la pièce en minuscules ; une pièce sans décision
/// n'y figure pas. Le texte porte l'heure, puis le réglage et sa raison.
Map<String, String> roomDecisions(
  List<RoomStatus> pRooms,
  List<AcUnit> pUnits,
  List<CommandEntry> pHistory,
) {
  final rDecisions = <String, String>{};
  for (final vRoom in pRooms) {
    ({DateTime at, String text})? vBest;
    for (final vUnit in pUnits) {
      if (vUnit.sensorName == null || !vRoom.sensors.contains(vUnit.sensorName)) {
        continue;
      }
      final vLast = lastPlanDecision(pHistory, {vUnit.name, maskHost(vUnit.host)});
      if (vLast != null && (vBest == null || vLast.at.isAfter(vBest.at))) {
        vBest = vLast;
      }
    }
    if (vBest != null) {
      rDecisions[vRoom.room.toLowerCase()] = _line(vBest.at, vBest.text);
    }
  }

  return rDecisions;
}

String _line(DateTime pAt, String pText) {
  final vTime =
      '${pAt.hour.toString().padLeft(2, '0')}:${pAt.minute.toString().padLeft(2, '0')}';
  final vText = '$vTime · $pText';

  return vText.length <= widgetDecisionMax
      ? vText
      : '${vText.substring(0, widgetDecisionMax - 1).trimRight()}…';
}
