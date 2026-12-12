/// Changements de réglage d'une clim du cloud Daikin entre deux lectures.
library;

import 'onecta.dart';

String _modeName(OnectaMode pMode) => switch (pMode) {
  OnectaMode.auto => 'automatique',
  OnectaMode.dry => 'sec',
  OnectaMode.cooling => 'froid',
  OnectaMode.heating => 'chaud',
  OnectaMode.fanOnly => 'ventilation',
};

String _degrees(double pValue) => pValue.toStringAsFixed(1).replaceAll('.', ',');

/// Texte de ce qui a changé entre deux lectures (marche ou arrêt, mode, consigne), ou null quand rien
/// ne change ou qu'une des deux lectures vient d'une unité hors ligne : son état est inconnu.
String? onectaChangeText(OnectaClim pBefore, OnectaClim pAfter) {
  if (!pBefore.online || !pAfter.online) {
    return null;
  }
  final rParts = <String>[];
  if (pBefore.on != pAfter.on) {
    rParts.add(pAfter.on ? 'marche' : 'arrêt');
  }
  final vMode = pAfter.mode;
  if (vMode != null && pBefore.mode != null && pBefore.mode != vMode) {
    rParts.add('mode ${_modeName(vMode)}');
  }
  final vSetpoint = pAfter.setpoint;
  if (vSetpoint != null && pBefore.setpoint != null && pBefore.setpoint != vSetpoint) {
    rParts.add('consigne ${_degrees(vSetpoint)} °C');
  }

  return rParts.isEmpty ? null : rParts.join(', ');
}

/// Ligne du journal détaillé pour une lecture : l'état lu, pour vérifier après coup ce que le cloud
/// annonçait (consigne comprise) à l'heure de la lecture.
String onectaReadSummary(OnectaClim pClim) {
  if (!pClim.online) {
    return '${pClim.name} : hors ligne';
  }
  final vMode = pClim.mode;
  final vSetpoint = pClim.setpoint;
  final vRoom = pClim.roomTemp;

  return '${pClim.name} : ${pClim.on ? 'marche' : 'arrêt'}'
      '${vMode == null ? '' : ', mode ${_modeName(vMode)}'}'
      '${vSetpoint == null ? '' : ', consigne ${_degrees(vSetpoint)} °C'}'
      '${vRoom == null ? '' : ', pièce ${_degrees(vRoom)} °C'}';
}
