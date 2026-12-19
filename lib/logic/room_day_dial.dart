/// Cadran de 24 h d'une pièce : la température moyenne de chaque heure de la dernière journée,
/// rangée par heure d'horloge pour qu'on lise d'un coup d'œil quand la pièce chauffe ou refroidit.
library;

import 'heating_costs.dart';
import 'house.dart';
import 'reading.dart';
import 'rooms.dart';
import 'sun_times.dart';

/// Une heure n'est renseignée qu'à partir de ce nombre de relevés.
const dialMinReadings = 1;

class DayDial {
  const DayDial({required this.hours, required this.currentHour});

  /// Température moyenne de chaque heure d'horloge (0 à 23) sur les 24 dernières heures, null sans
  /// relevé.
  final List<double?> hours;

  /// Heure d'horloge en cours, repère du cadran.
  final int currentHour;

  bool get isEmpty => hours.every((pHour) => pHour == null);

  double? get lowest => _extreme((pA, pB) => pA < pB ? pA : pB);
  double? get highest => _extreme((pA, pB) => pA > pB ? pA : pB);

  /// Heure d'horloge du plus bas et du plus haut ; la première en cas d'égalité, null sans relevé.
  int? get lowestHour => _hourOf(lowest);
  int? get highestHour => _hourOf(highest);

  int? _hourOf(double? pValue) {
    if (pValue == null) {
      return null;
    }
    final vHour = hours.indexOf(pValue);

    return vHour < 0 ? null : vHour;
  }

  double? _extreme(double Function(double, double) pPick) {
    final vValues = hours.whereType<double>();

    return vValues.isEmpty ? null : vValues.reduce(pPick);
  }
}

/// Cadran des 24 heures qui précèdent [pNow], à partir des relevés de tous les capteurs de la
/// pièce. Un relevé futur est ignoré.
DayDial dayDial(Iterable<Reading> pReadings, DateTime pNow) {
  final vHourStart = DateTime(pNow.year, pNow.month, pNow.day, pNow.hour);
  final vFrom = vHourStart.subtract(const Duration(hours: 23));
  final vSums = List<double>.filled(24, 0);
  final vCounts = List<int>.filled(24, 0);
  for (final vReading in pReadings) {
    if (vReading.at.isBefore(vFrom) || vReading.at.isAfter(pNow)) {
      continue;
    }
    vSums[vReading.at.hour] += vReading.temp;
    vCounts[vReading.at.hour]++;
  }

  return DayDial(
    hours: [
      for (var vHour = 0; vHour < 24; vHour++)
        vCounts[vHour] < dialMinReadings ? null : vSums[vHour] / vCounts[vHour],
    ],
    currentHour: pNow.hour,
  );
}

/// Repères posés autour du cadran : les heures creuses du tarif, le jour entre lever et coucher du
/// soleil. Les heures sont celles de l'horloge, comme les cases du cadran.
class DialMarks {
  const DialMarks({required this.cheap, this.sunrise, this.sunset});

  /// Vrai pour chaque heure d'horloge (0 à 23) en heures creuses.
  final List<bool> cheap;

  /// Lever et coucher en heures décimales (7,5 pour 7 h 30) ; null sans lieu ou sans lever.
  final double? sunrise;
  final double? sunset;

  bool get hasCheap => cheap.any((pHour) => pHour);
  bool get hasSun => sunrise != null && sunset != null;
  bool get isEmpty => !hasCheap && !hasSun;
}

/// Repères du jour [pDay] : heures creuses de [pOffPeak] et soleil au lieu [pLocation], chacun
/// absent quand il n'est pas connu.
DialMarks dialMarks(DateTime pDay, {OffPeak? pOffPeak, HouseLocation? pLocation}) {
  final vOff = pOffPeak != null && pOffPeak.isValid ? pOffPeak : null;
  final vSun = pLocation == null ? null : sunTimes(pLocation.latitude, pLocation.longitude, pDay);
  double decimal(DateTime pAt) => pAt.hour + pAt.minute / 60;

  return DialMarks(
    cheap: [
      for (var vHour = 0; vHour < 24; vHour++)
        vOff != null && vOff.contains(DateTime(pDay.year, pDay.month, pDay.day, vHour)),
    ],
    sunrise: vSun == null ? null : decimal(vSun.sunrise),
    sunset: vSun == null ? null : decimal(vSun.sunset),
  );
}

/// La journée de chaque pièce côte à côte : le cadran des 24 dernières heures de chacune, à partir
/// des relevés de ses capteurs. Les pièces sans relevé sur la journée sont gardées, cadran vide.
List<({String room, DayDial dial})> roomsDay(
  List<RoomStatus> pRooms,
  List<Sensor> pSensors,
  DateTime pNow,
) => [
  for (final vRoom in pRooms)
    (
      room: vRoom.room,
      dial: dayDial([
        for (final vSensor in pSensors)
          if (vRoom.sensors.contains(vSensor.name)) ...vSensor.readings,
      ], pNow),
    ),
];
