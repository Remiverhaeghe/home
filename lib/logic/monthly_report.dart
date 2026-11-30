/// Rapport d'un mois : pour chaque pièce rangée, température moyenne et extrêmes, humidité
/// moyenne, et les notes de la maison du mois. Les données du rapport PDF mensuel.
library;

import 'house.dart';
import 'notes.dart';
import 'reading.dart';
import 'rooms.dart';

class MonthRoom {
  const MonthRoom({
    required this.room,
    required this.meanTemp,
    required this.minTemp,
    required this.maxTemp,
    required this.meanHumidity,
    required this.readings,
  });

  final String room;
  final double meanTemp;
  final double minTemp;
  final double maxTemp;
  final double meanHumidity;
  final int readings;
}

class MonthlyReport {
  const MonthlyReport({required this.month, required this.rooms, required this.notes});

  /// Premier jour du mois, à minuit.
  final DateTime month;

  /// Pièces ayant au moins un relevé dans le mois, par ordre alphabétique.
  final List<MonthRoom> rooms;

  /// Notes du mois, de la plus ancienne à la plus récente.
  final List<HouseNote> notes;
}

/// Rapport du mois de [pMonth] (n'importe quel jour du mois).
MonthlyReport buildMonthlyReport(
  List<Sensor> pSensors,
  House pHouse,
  DateTime pMonth,
  List<HouseNote> pNotes,
) {
  final vFirst = DateTime(pMonth.year, pMonth.month);
  final vNext = DateTime(pMonth.year, pMonth.month + 1);
  bool inMonth(DateTime pAt) => !pAt.isBefore(vFirst) && pAt.isBefore(vNext);
  final rRooms = <MonthRoom>[];
  for (final vRoom in roomStatuses(pSensors, pHouse)) {
    final vReadings = [
      for (final vSensor in pSensors)
        if (vRoom.sensors.contains(vSensor.name))
          for (final vReading in vSensor.readings)
            if (inMonth(vReading.at)) vReading,
    ];
    if (vReadings.isEmpty) {
      continue;
    }
    final vTemps = vReadings.map((pReading) => pReading.temp);
    rRooms.add(
      MonthRoom(
        room: vRoom.room,
        meanTemp: vTemps.reduce((pA, pB) => pA + pB) / vReadings.length,
        minTemp: vTemps.reduce((pA, pB) => pA < pB ? pA : pB),
        maxTemp: vTemps.reduce((pA, pB) => pA > pB ? pA : pB),
        meanHumidity:
            vReadings.map((pReading) => pReading.humidity).reduce((pA, pB) => pA + pB) /
            vReadings.length,
        readings: vReadings.length,
      ),
    );
  }
  rRooms.sort((pA, pB) => pA.room.compareTo(pB.room));
  final vNotes = [
    for (final vNote in pNotes)
      if (inMonth(vNote.at)) vNote,
  ]..sort((pA, pB) => pA.at.compareTo(pB.at));

  return MonthlyReport(month: vFirst, rooms: rRooms, notes: vNotes);
}
