/// Grille « jour × heure » d'un capteur : la température moyenne de chaque heure de chacun des
/// derniers jours, pour voir d'un coup d'œil les heures froides, les jours de chauffage et les
/// trous de relevé.
library;

import 'reading.dart';

/// Une ligne de la grille : un jour et la température moyenne de ses 24 heures (null sans relevé).
class HourGridRow {
  const HourGridRow({required this.day, required this.hours});

  final DateTime day;
  final List<double?> hours;
}

class HourGrid {
  const HourGrid({required this.rows, required this.min, required this.max});

  /// Du plus ancien au plus récent ; seuls les jours qui ont au moins un relevé y figurent.
  final List<HourGridRow> rows;

  /// Températures extrêmes des moyennes horaires, pour l'échelle de couleur.
  final double min;
  final double max;

  bool get isEmpty => rows.isEmpty;
}

/// Grille des [pDays] derniers jours avant [pNow], aujourd'hui compris. Un jour sans relevé est
/// retiré, une heure sans relevé reste vide.
HourGrid hourGrid(List<Reading> pReadings, DateTime pNow, {int pDays = 30}) {
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);
  final vFirst = DateTime(vToday.year, vToday.month, vToday.day - (pDays - 1));
  final vSums = <DateTime, List<double>>{};
  final vCounts = <DateTime, List<int>>{};
  for (final vReading in pReadings) {
    final vDay = DateTime(vReading.at.year, vReading.at.month, vReading.at.day);
    if (vDay.isBefore(vFirst) || vDay.isAfter(vToday)) {
      continue;
    }
    final vSum = vSums.putIfAbsent(vDay, () => List.filled(24, 0));
    final vCount = vCounts.putIfAbsent(vDay, () => List.filled(24, 0));
    vSum[vReading.at.hour] += vReading.temp;
    vCount[vReading.at.hour]++;
  }

  final rRows = <HourGridRow>[];
  var vMin = double.infinity;
  var vMax = double.negativeInfinity;
  for (var vBack = pDays - 1; vBack >= 0; vBack--) {
    final vDay = DateTime(vToday.year, vToday.month, vToday.day - vBack);
    final vSum = vSums[vDay];
    final vCount = vCounts[vDay];
    if (vSum == null || vCount == null) {
      continue;
    }
    final vHours = <double?>[
      for (var vHour = 0; vHour < 24; vHour++)
        vCount[vHour] == 0 ? null : vSum[vHour] / vCount[vHour],
    ];
    for (final vValue in vHours.whereType<double>()) {
      vMin = vValue < vMin ? vValue : vMin;
      vMax = vValue > vMax ? vValue : vMax;
    }
    rRows.add(HourGridRow(day: vDay, hours: vHours));
  }

  return HourGrid(
    rows: rRows,
    min: rRows.isEmpty ? 0 : vMin,
    max: rRows.isEmpty ? 0 : vMax,
  );
}
