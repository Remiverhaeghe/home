/// Alertes rangées par pièce : la liste des pièces et la fiche montrent ce qui cloche là où ça se
/// passe, au lieu de l'envoyer seulement dans le bloc d'alertes de l'accueil.
library;

import 'alerts.dart';
import 'house.dart';

/// Alertes de chaque pièce, les plus graves d'abord ; un capteur sans pièce n'apparaît pas.
Map<String, List<SensorAlert>> alertsByRoom(List<SensorAlert> pAlerts, House pHouse) {
  final rByRoom = <String, List<SensorAlert>>{};
  for (final vAlert in pAlerts) {
    final vRoom = pHouse.placeOf(vAlert.sensorName).room.trim();
    if (vRoom.isNotEmpty) {
      rByRoom.putIfAbsent(vRoom, () => []).add(vAlert);
    }
  }
  for (final vList in rByRoom.values) {
    vList.sort((pA, pB) => alertLevel(pB.kind).index.compareTo(alertLevel(pA.kind).index));
  }

  return rByRoom;
}

/// Niveau le plus grave d'une liste d'alertes ; null sans alerte.
AlertLevel? worstLevel(List<SensorAlert> pAlerts) {
  AlertLevel? rWorst;
  for (final vAlert in pAlerts) {
    final vLevel = alertLevel(vAlert.kind);
    if (rWorst == null || vLevel.index > rWorst.index) {
      rWorst = vLevel;
    }
  }

  return rWorst;
}
