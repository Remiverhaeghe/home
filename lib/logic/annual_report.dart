/// Bilan d'une année : pour chaque pièce rangée, température moyenne et extrêmes, humidité
/// moyenne, mois le plus chaud et le plus froid ; la dépense de chauffage des mois chiffrables ;
/// les dépenses de chantier et les notes de l'année. Les données du PDF annuel.
library;

import 'heating_costs.dart';
import 'house.dart';
import 'month_heating.dart';
import 'notes.dart';
import 'pellet_runs.dart';
import 'reading.dart';
import 'rooms.dart';
import 'site_budget.dart';

class YearRoom {
  const YearRoom({
    required this.room,
    required this.meanTemp,
    required this.minTemp,
    required this.maxTemp,
    required this.meanHumidity,
    required this.warmestMonth,
    required this.coldestMonth,
    required this.readings,
  });

  final String room;
  final double meanTemp;
  final double minTemp;
  final double maxTemp;
  final double meanHumidity;

  /// Mois (1 à 12) dont la température moyenne est la plus haute, et la plus basse.
  final int warmestMonth;
  final int coldestMonth;
  final int readings;
}

/// Dépense de chauffage des mois de l'année que les jours gardés permettent de chiffrer.
class YearHeating {
  const YearHeating({required this.total, required this.months, this.clim, this.stove});

  final double total;

  /// Nombre de mois chiffrés, sur 12.
  final int months;
  final double? clim;
  final double? stove;
}

class AnnualReport {
  const AnnualReport({
    required this.year,
    required this.rooms,
    required this.notes,
    required this.expenses,
    this.heating,
  });

  final int year;

  /// Pièces ayant au moins un relevé dans l'année, par ordre alphabétique.
  final List<YearRoom> rooms;

  /// Notes de l'année, de la plus ancienne à la plus récente.
  final List<HouseNote> notes;

  /// Dépenses de chantier faites dans l'année.
  final List<BudgetItem> expenses;

  /// Null quand aucun mois de l'année n'est chiffrable.
  final YearHeating? heating;
}

/// Dépenses faites dans l'année [pYear].
List<BudgetItem> itemsOfYear(List<BudgetItem> pItems, int pYear) => [
  for (final vItem in pItems)
    if (vItem.at.year == pYear) vItem,
];

/// Chauffage de l'année [pYear] : somme des mois que [monthHeating] sait chiffrer. L'appli ne garde
/// que [keptRunDays] jours de marche : le chiffre est donc partiel, et [YearHeating.months] le dit.
YearHeating? yearHeating({
  required AcRuns pAc,
  required Iterable<String> pHosts,
  required PelletRuns? pPellet,
  required int pYear,
  required DateTime pNow,
}) {
  var vTotal = 0.0;
  var vMonths = 0;
  double? vClim;
  double? vStove;
  for (var vMonth = 1; vMonth <= 12; vMonth++) {
    final vHeating = monthHeating(
      pAc: pAc,
      pHosts: pHosts,
      pPellet: pPellet,
      pMonth: DateTime(pYear, vMonth),
      pNow: pNow,
    );
    if (vHeating == null) {
      continue;
    }
    vMonths++;
    vTotal += vHeating.total;
    if (vHeating.clim != null) {
      vClim = (vClim ?? 0) + vHeating.clim!;
    }
    if (vHeating.stove != null) {
      vStove = (vStove ?? 0) + vHeating.stove!;
    }
  }

  return vMonths == 0
      ? null
      : YearHeating(total: vTotal, months: vMonths, clim: vClim, stove: vStove);
}

/// Bilan de l'année [pYear].
AnnualReport buildAnnualReport(
  List<Sensor> pSensors,
  House pHouse,
  int pYear,
  List<HouseNote> pNotes, {
  List<BudgetItem> pExpenses = const [],
  YearHeating? pHeating,
}) {
  final rRooms = <YearRoom>[];
  for (final vRoom in roomStatuses(pSensors, pHouse)) {
    final vReadings = [
      for (final vSensor in pSensors)
        if (vRoom.sensors.contains(vSensor.name))
          for (final vReading in vSensor.readings)
            if (vReading.at.year == pYear) vReading,
    ];
    if (vReadings.isEmpty) {
      continue;
    }
    final vSums = List<double>.filled(13, 0);
    final vCounts = List<int>.filled(13, 0);
    var vTemp = 0.0;
    var vHumidity = 0.0;
    var vMin = vReadings.first.temp;
    var vMax = vReadings.first.temp;
    for (final vReading in vReadings) {
      vTemp += vReading.temp;
      vHumidity += vReading.humidity;
      vMin = vReading.temp < vMin ? vReading.temp : vMin;
      vMax = vReading.temp > vMax ? vReading.temp : vMax;
      vSums[vReading.at.month] += vReading.temp;
      vCounts[vReading.at.month]++;
    }
    var vWarmest = 0;
    var vColdest = 0;
    for (var vMonth = 1; vMonth <= 12; vMonth++) {
      if (vCounts[vMonth] == 0) {
        continue;
      }
      final vMean = vSums[vMonth] / vCounts[vMonth];
      if (vWarmest == 0 || vMean > vSums[vWarmest] / vCounts[vWarmest]) {
        vWarmest = vMonth;
      }
      if (vColdest == 0 || vMean < vSums[vColdest] / vCounts[vColdest]) {
        vColdest = vMonth;
      }
    }
    rRooms.add(
      YearRoom(
        room: vRoom.room,
        meanTemp: vTemp / vReadings.length,
        minTemp: vMin,
        maxTemp: vMax,
        meanHumidity: vHumidity / vReadings.length,
        warmestMonth: vWarmest,
        coldestMonth: vColdest,
        readings: vReadings.length,
      ),
    );
  }
  rRooms.sort((pA, pB) => pA.room.compareTo(pB.room));
  final vNotes = [
    for (final vNote in pNotes)
      if (vNote.at.year == pYear) vNote,
  ]..sort((pA, pB) => pA.at.compareTo(pB.at));

  return AnnualReport(
    year: pYear,
    rooms: rRooms,
    notes: vNotes,
    expenses: itemsOfYear(pExpenses, pYear),
    heating: pHeating,
  );
}
