/// Rapport d'une semaine entière (du lundi au dimanche) : pour chaque pièce, température moyenne et
/// extrêmes, humidité moyenne, écart de température avec la semaine d'avant, et les notes de la
/// maison. Les données du PDF hebdomadaire.
library;

import 'house.dart';
import 'notes.dart';
import 'reading.dart';
import 'rooms.dart';

class WeekRoom {
  const WeekRoom({
    required this.room,
    required this.meanTemp,
    required this.minTemp,
    required this.maxTemp,
    required this.meanHumidity,
    this.previousMeanTemp,
  });

  final String room;
  final double meanTemp;
  final double minTemp;
  final double maxTemp;
  final double meanHumidity;

  /// Température moyenne de la semaine d'avant ; null sans relevé cette semaine-là.
  final double? previousMeanTemp;

  /// Écart avec la semaine d'avant, en °C ; null sans point de comparaison.
  double? get delta => previousMeanTemp == null ? null : meanTemp - previousMeanTemp!;
}

class WeeklyReport {
  const WeeklyReport({required this.start, required this.rooms, required this.notes});

  /// Lundi de la semaine, à minuit.
  final DateTime start;

  /// Pièces ayant au moins un relevé dans la semaine, par ordre alphabétique.
  final List<WeekRoom> rooms;

  /// Notes de la semaine, de la plus ancienne à la plus récente.
  final List<HouseNote> notes;
}

/// Lundi de la dernière semaine terminée à [pNow] : si on est un lundi, la semaine qui vient de finir.
DateTime lastFullWeekStart(DateTime pNow) {
  final vToday = DateTime(pNow.year, pNow.month, pNow.day);

  return DateTime(vToday.year, vToday.month, vToday.day - (vToday.weekday - 1) - 7);
}

/// Rapport de la semaine qui commence le lundi [pStart] (heure locale, minuit).
WeeklyReport buildWeeklyReport(
  List<Sensor> pSensors,
  House pHouse,
  DateTime pStart,
  List<HouseNote> pNotes,
) {
  final vEnd = DateTime(pStart.year, pStart.month, pStart.day + 7);
  final vBefore = DateTime(pStart.year, pStart.month, pStart.day - 7);
  List<Reading> within(List<String> pNames, DateTime pFrom, DateTime pTo) => [
    for (final vSensor in pSensors)
      if (pNames.contains(vSensor.name))
        for (final vReading in vSensor.readings)
          if (!vReading.at.isBefore(pFrom) && vReading.at.isBefore(pTo)) vReading,
  ];
  double mean(Iterable<double> pValues) => pValues.reduce((pA, pB) => pA + pB) / pValues.length;
  final rRooms = <WeekRoom>[];
  for (final vRoom in roomStatuses(pSensors, pHouse)) {
    final vReadings = within(vRoom.sensors, pStart, vEnd);
    if (vReadings.isEmpty) {
      continue;
    }
    final vTemps = vReadings.map((pReading) => pReading.temp);
    final vPrevious = within(vRoom.sensors, vBefore, pStart);
    rRooms.add(
      WeekRoom(
        room: vRoom.room,
        meanTemp: mean(vTemps),
        minTemp: vTemps.reduce((pA, pB) => pA < pB ? pA : pB),
        maxTemp: vTemps.reduce((pA, pB) => pA > pB ? pA : pB),
        meanHumidity: mean(vReadings.map((pReading) => pReading.humidity)),
        previousMeanTemp: vPrevious.isEmpty
            ? null
            : mean(vPrevious.map((pReading) => pReading.temp)),
      ),
    );
  }
  rRooms.sort((pA, pB) => pA.room.compareTo(pB.room));
  final vNotes = [
    for (final vNote in pNotes)
      if (!vNote.at.isBefore(pStart) && vNote.at.isBefore(vEnd)) vNote,
  ]..sort((pA, pB) => pA.at.compareTo(pB.at));

  return WeeklyReport(start: pStart, rooms: rRooms, notes: vNotes);
}
