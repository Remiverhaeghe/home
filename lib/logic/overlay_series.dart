/// Plusieurs capteurs sur les mêmes courbes : moyennes par jour alignées sur les jours où au moins
/// un des capteurs a des relevés. Pur calcul, sans Flutter.
library;

import 'climate_stats.dart';
import 'reading.dart';

/// Nombre de capteurs superposés au plus : au-delà, les courbes ne se distinguent plus.
const overlayMaxSensors = 6;

/// Jours montrés au plus, les plus récents.
const overlayMaxDays = 30;

/// Une courbe : une valeur par jour de [OverlayData.days], null quand le capteur n'a rien relevé ce
/// jour-là.
class OverlaySeries {
  const OverlaySeries({required this.name, required this.temps, required this.humidities});

  final String name;
  final List<double?> temps;
  final List<double?> humidities;
}

/// Les jours (du plus ancien au plus récent) et une courbe par capteur.
class OverlayData {
  const OverlayData({required this.days, required this.series});

  final List<DateTime> days;
  final List<OverlaySeries> series;

  /// Vrai quand il y a au moins deux jours à tracer.
  bool get drawable => days.length >= 2;
}

/// Moyennes par jour des capteurs de [pBySensor] (nom du capteur vers relevés), limitées aux
/// [overlayMaxDays] derniers jours ; au plus [overlayMaxSensors] capteurs, dans l'ordre donné.
OverlayData overlayDays(Map<String, List<Reading>> pBySensor) {
  final vChosen = pBySensor.entries.take(overlayMaxSensors).toList();
  final vAverages = {
    for (final vEntry in vChosen)
      vEntry.key: {for (final vDay in dailyAverages(vEntry.value)) vDay.day: vDay},
  };
  final vAll = <DateTime>{for (final vByDay in vAverages.values) ...vByDay.keys}.toList()..sort();
  final vDays = vAll.length > overlayMaxDays ? vAll.sublist(vAll.length - overlayMaxDays) : vAll;

  return OverlayData(
    days: vDays,
    series: [
      for (final vEntry in vChosen)
        OverlaySeries(
          name: vEntry.key,
          temps: [for (final vDay in vDays) vAverages[vEntry.key]![vDay]?.temp],
          humidities: [for (final vDay in vDays) vAverages[vEntry.key]![vDay]?.humidity],
        ),
    ],
  );
}

/// Plus bas et plus haut de [pValues] sans les trous ; null quand il n'y a aucune valeur.
({double low, double high})? overlayRange(Iterable<List<double?>> pValues) {
  double? vLow;
  double? vHigh;
  for (final vList in pValues) {
    for (final vValue in vList) {
      if (vValue == null) {
        continue;
      }
      vLow = vLow == null || vValue < vLow ? vValue : vLow;
      vHigh = vHigh == null || vValue > vHigh ? vValue : vHigh;
    }
  }

  return vLow == null || vHigh == null ? null : (low: vLow, high: vHigh);
}
