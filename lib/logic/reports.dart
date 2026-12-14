/// Bilans en notification autres que le résumé du matin : celui du soir (extrêmes du jour) et
/// celui du lundi (la semaine écoulée comparée à la précédente). Calculés sur les relevés des
/// pièces nommées, hors capteurs du dehors.
library;

import 'day_summary.dart';
import 'house.dart';
import 'notice_texts.dart';
import 'reading.dart';
import 'units.dart';

/// Heure de départ du bilan du soir quand rien n'est choisi, et heures proposées.
const eveningHour = 20;
const eveningHourChoices = [17, 18, 19, 20, 21, 22];

/// Heure d'un relevé, sur 24 h ou sur 12 h selon le choix. Écrite à la main : le service n'initialise
/// pas les données de date d'intl, qu'un format de locale exigerait.
String _clock(Units pUnits, DateTime pAt) {
  final vMinutes = pAt.minute.toString().padLeft(2, '0');
  if (!pUnits.clock12h) {
    return '${pAt.hour.toString().padLeft(2, '0')}:$vMinutes';
  }
  final vHour = pAt.hour % 12 == 0 ? 12 : pAt.hour % 12;

  return '$vHour:$vMinutes ${pAt.hour < 12 ? 'AM' : 'PM'}';
}

/// Capteurs d'une pièce nommée à l'intérieur, avec le nom de la pièce.
Iterable<(String, Sensor)> _indoor(List<Sensor> pSensors, House pHouse) sync* {
  for (final vSensor in pSensors) {
    final vPlace = pHouse.placeOf(vSensor.name);
    final vRoom = vPlace.room.trim();
    if (!vPlace.outdoor && vRoom.isNotEmpty) {
      yield (vRoom, vSensor);
    }
  }
}

bool _sameDay(DateTime pA, DateTime pB) =>
    pA.year == pB.year && pA.month == pB.month && pA.day == pB.day;

/// Bilan du soir : le plus froid, le plus chaud et le plus humide de la journée, avec l'heure.
/// Null quand aucune pièce n'a de relevé aujourd'hui.
DaySummary? buildEveningSummary(
  List<Sensor> pSensors,
  House pHouse,
  DateTime pNow, {
  Units? pUnits,
}) {
  final vUnits = pUnits ?? Units();
  (String, Reading)? vLow;
  (String, Reading)? vHigh;
  (String, Reading)? vWet;
  for (final (vRoom, vSensor) in _indoor(pSensors, pHouse)) {
    for (final vReading in vSensor.readings) {
      if (!_sameDay(vReading.at, pNow)) {
        continue;
      }
      if (vLow == null || vReading.temp < vLow.$2.temp) {
        vLow = (vRoom, vReading);
      }
      if (vHigh == null || vReading.temp > vHigh.$2.temp) {
        vHigh = (vRoom, vReading);
      }
      if (vWet == null || vReading.humidity > vWet.$2.humidity) {
        vWet = (vRoom, vReading);
      }
    }
  }
  if (vLow == null || vHigh == null || vWet == null) {
    return null;
  }

  final vTexts = NoticeTexts.of(vUnits.locale);

  return DaySummary(
    title: vTexts.eveningTitle,
    body: [
      vTexts.coldestOfDay(vLow.$1, vUnits.temp(vLow.$2.temp), _clock(vUnits, vLow.$2.at)),
      vTexts.hottestOfDay(vHigh.$1, vUnits.temp(vHigh.$2.temp), _clock(vUnits, vHigh.$2.at)),
      vTexts.wettestOfDay(vWet.$1, '${vWet.$2.humidity.round()} %', _clock(vUnits, vWet.$2.at)),
    ].join(' '),
  );
}

/// Température moyenne des relevés d'une plage, avec le nombre de relevés.
({double mean, int count})? _mean(Iterable<Reading> pReadings) {
  var vSum = 0.0;
  var vCount = 0;
  for (final vReading in pReadings) {
    vSum += vReading.temp;
    vCount++;
  }

  return vCount == 0 ? null : (mean: vSum / vCount, count: vCount);
}

/// Bilan de la semaine : température moyenne des sept derniers jours, comparée aux sept jours
/// d'avant quand ils ont des relevés, et pièce la plus fraîche. Null sans relevé cette semaine.
DaySummary? buildWeeklySummary(
  List<Sensor> pSensors,
  House pHouse,
  DateTime pNow, {
  Units? pUnits,
  List<String> pBorderline = const [],
}) {
  final vUnits = pUnits ?? Units();
  final vWeekStart = pNow.subtract(const Duration(days: 7));
  final vBeforeStart = pNow.subtract(const Duration(days: 14));
  final vThis = <Reading>[];
  final vBefore = <Reading>[];
  final vByRoom = <String, List<Reading>>{};
  for (final (vRoom, vSensor) in _indoor(pSensors, pHouse)) {
    for (final vReading in vSensor.readings) {
      if (vReading.at.isAfter(vWeekStart) && !vReading.at.isAfter(pNow)) {
        vThis.add(vReading);
        vByRoom.putIfAbsent(vRoom, () => []).add(vReading);
      } else if (vReading.at.isAfter(vBeforeStart) && !vReading.at.isAfter(vWeekStart)) {
        vBefore.add(vReading);
      }
    }
  }
  final vMean = _mean(vThis);
  if (vMean == null) {
    return null;
  }
  final vPrevious = _mean(vBefore);
  final vColdest = vByRoom.entries
      .map((pEntry) => (pEntry.key, _mean(pEntry.value)!.mean))
      .reduce((pA, pB) => pA.$2 <= pB.$2 ? pA : pB);
  final vTexts = NoticeTexts.of(vUnits.locale);
  final vCompare = vPrevious == null
      ? ''
      : vTexts.weeklyCompare(vUnits.delta(vMean.mean - vPrevious.mean));

  return DaySummary(
    title: vTexts.weeklyTitle,
    body: [
      vTexts.weeklyMean(vUnits.temp(vMean.mean), vCompare),
      vTexts.weeklyColdest(vColdest.$1, vUnits.temp(vColdest.$2)),
      if (pBorderline.isNotEmpty) vTexts.weeklyBorderline(pBorderline.join(', ')),
    ].join(' '),
  );
}

/// Le bilan du lundi part le lundi, à partir de [pHour], une fois.
bool weeklyDue(DateTime pNow, {required DateTime? pLastSent, int pHour = summaryHour}) =>
    pNow.weekday == DateTime.monday && summaryDue(pNow, pLastSent: pLastSent, pHour: pHour);
