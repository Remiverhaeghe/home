/// Analyses qui croisent les relevés dans le temps et entre les pièces : mois comparé à l'an
/// passé, grille heure et jour, pic d'humidité habituel, inertie, changement d'habitude, classement
/// de confort, point de rosée par pièce, degrés-jours et effet d'une note dans toutes les pièces.
/// Tout vient des relevés ; sans assez de données, le résultat est null.
library;

import 'alerts.dart';
import 'analysis.dart';
import 'climate_stats.dart';
import 'house.dart';
import 'insights.dart';
import 'notes.dart';
import 'reading.dart';

/// Nombre minimal de relevés pour qu'une moyenne compte.
const trendMinReadings = 24;

double _mean(Iterable<double> pValues) => pValues.reduce((pA, pB) => pA + pB) / pValues.length;

/// Température moyenne du mois en cours (jusqu'à maintenant) et du même mois l'an passé.
class MonthVsYear {
  const MonthVsYear({required this.thisMonth, required this.lastYear});

  final double thisMonth;
  final double lastYear;
  double get delta => thisMonth - lastYear;
}

MonthVsYear? monthVsLastYear(List<Reading> pReadings, DateTime pNow) {
  final vStart = DateTime(pNow.year, pNow.month);
  final vLastStart = DateTime(pNow.year - 1, pNow.month);
  final vLastEnd = DateTime(pNow.year - 1, pNow.month + 1);
  final vNow = [
    for (final vR in pReadings)
      if (!vR.at.isBefore(vStart) && !vR.at.isAfter(pNow)) vR.temp,
  ];
  final vLast = [
    for (final vR in pReadings)
      if (!vR.at.isBefore(vLastStart) && vR.at.isBefore(vLastEnd)) vR.temp,
  ];
  if (vNow.length < trendMinReadings || vLast.length < trendMinReadings) {
    return null;
  }

  return MonthVsYear(thisMonth: _mean(vNow), lastYear: _mean(vLast));
}

/// Température moyenne par jour de la semaine (0 = lundi) et par heure ; null sans relevé.
List<List<double?>> weekdayHourGrid(List<Reading> pReadings) {
  final vSums = List.generate(7, (_) => List.filled(24, 0.0));
  final vCounts = List.generate(7, (_) => List.filled(24, 0));
  for (final vR in pReadings) {
    vSums[vR.at.weekday - 1][vR.at.hour] += vR.temp;
    vCounts[vR.at.weekday - 1][vR.at.hour]++;
  }

  return [
    for (var vDay = 0; vDay < 7; vDay++)
      [
        for (var vHour = 0; vHour < 24; vHour++)
          vCounts[vDay][vHour] == 0 ? null : vSums[vDay][vHour] / vCounts[vDay][vHour],
      ],
  ];
}

/// Heure où l'humidité atteint le plus souvent son pic après une montée rapide (douche, cuisson) et
/// nombre d'épisodes.
class HumidityHabit {
  const HumidityHabit({required this.hour, required this.count});

  final int hour;
  final int count;
}

/// Il faut au moins [habitMinEpisodes] épisodes à la même heure pour parler d'habitude.
const habitMinEpisodes = 3;

/// Épisodes de montée rapide sur les [pDays] derniers jours, rangés par heure ; un épisode qui dure
/// n'est compté qu'une fois par heure écoulée.
HumidityHabit? humidityHabit(List<Reading> pReadings, {int pDays = 30}) {
  if (pReadings.length < 2) {
    return null;
  }
  final vFrom = pReadings.last.at.subtract(Duration(days: pDays));
  final vByHour = List.filled(24, 0);
  DateTime? vLastEpisode;
  for (var vIndex = 1; vIndex < pReadings.length; vIndex++) {
    final vR = pReadings[vIndex];
    if (vR.at.isBefore(vFrom) || vR.humidity < ventilateFrom) {
      continue;
    }
    Reading? vLow;
    for (var vBack = vIndex - 1; vBack >= 0; vBack--) {
      final vAge = vR.at.difference(pReadings[vBack].at);
      if (vAge > ventilateWindow) {
        break;
      }
      if (vAge >= ventilateMinSpan && (vLow == null || pReadings[vBack].humidity < vLow.humidity)) {
        vLow = pReadings[vBack];
      }
    }
    if (vLow != null &&
        vR.humidity - vLow.humidity >= ventilateRise &&
        (vLastEpisode == null || vR.at.difference(vLastEpisode) >= const Duration(hours: 1))) {
      vByHour[vR.at.hour]++;
      vLastEpisode = vR.at;
    }
  }
  var vBest = 0;
  for (var vHour = 1; vHour < 24; vHour++) {
    if (vByHour[vHour] > vByHour[vBest]) {
      vBest = vHour;
    }
  }

  return vByHour[vBest] >= habitMinEpisodes
      ? HumidityHabit(hour: vBest, count: vByHour[vBest])
      : null;
}

/// Temps que met la pièce à perdre 1 °C quand elle se refroidit ; null sans baisse mesurable. Plus
/// il est long, plus la pièce garde sa chaleur.
Duration? inertiaPerDegree(List<Reading> pReadings) {
  final vRate = coolingRate(pReadings);

  return vRate == null || vRate <= 0 ? null : Duration(minutes: (60 / vRate).round());
}

enum DayPart { night, day, evening }

DayPart _partOf(int pHour) => pHour < 6
    ? DayPart.night
    : pHour < 18
    ? DayPart.day
    : DayPart.evening;

/// Moyenne d'une partie de la journée qui a changé d'au moins [behaviourShift] °C d'une quinzaine à
/// l'autre : chauffage réglé autrement, occupation différente.
const behaviourShift = 1.5;

class BehaviourChange {
  const BehaviourChange({required this.part, required this.delta});

  final DayPart part;
  final double delta;
}

BehaviourChange? behaviourChange(List<Reading> pReadings, DateTime pNow) {
  final vSplit = pNow.subtract(const Duration(days: 14));
  final vFrom = pNow.subtract(const Duration(days: 28));
  BehaviourChange? rBest;
  for (final vPart in DayPart.values) {
    final vRecent = [
      for (final vR in pReadings)
        if (vR.at.isAfter(vSplit) && !vR.at.isAfter(pNow) && _partOf(vR.at.hour) == vPart) vR.temp,
    ];
    final vBefore = [
      for (final vR in pReadings)
        if (vR.at.isAfter(vFrom) && !vR.at.isAfter(vSplit) && _partOf(vR.at.hour) == vPart) vR.temp,
    ];
    if (vRecent.length < trendMinReadings || vBefore.length < trendMinReadings) {
      continue;
    }
    final vDelta = _mean(vRecent) - _mean(vBefore);
    if (vDelta.abs() >= behaviourShift && (rBest == null || vDelta.abs() > rBest.delta.abs())) {
      rBest = BehaviourChange(part: vPart, delta: vDelta);
    }
  }

  return rBest;
}

/// Capteurs de la maison, sans ceux placés dehors.
Iterable<Sensor> _indoor(List<Sensor> pSensors, House pHouse) =>
    pSensors.where((pS) => !pHouse.placeOf(pS.name).outdoor);

/// Part du temps passé dans la plage de confort sur 7 jours, par capteur, du meilleur au moins bon.
class ComfortRank {
  const ComfortRank({required this.name, required this.share});

  final String name;
  final double share;
}

List<ComfortRank> comfortRanking(List<Sensor> pSensors, House pHouse, DateTime pNow) {
  final vFrom = pNow.subtract(const Duration(days: 7));

  return [
    for (final vSensor in _indoor(pSensors, pHouse))
      if (comfortHours([
            for (final vR in vSensor.readings)
              if (vR.at.isAfter(vFrom)) vR,
          ])
          case final ComfortShare vShare when vShare.totalHours >= 12)
        ComfortRank(
          name: pHouse.placeOf(vSensor.name).room.trim().isEmpty
              ? vSensor.title
              : pHouse.placeOf(vSensor.name).room.trim(),
          share: vShare.share,
        ),
  ]..sort((pA, pB) => pB.share.compareTo(pA.share));
}

/// Point de rosée d'une pièce d'après sa dernière mesure récente, avec l'écart à la température.
class DewRoom {
  const DewRoom({required this.name, required this.dew, required this.margin, required this.risk});

  final String name;
  final double dew;
  final double margin;

  /// Vrai quand la marge est sous [condensationMargin].
  final bool risk;
}

/// Seule une mesure de moins de deux heures compte.
List<DewRoom> dewByRoom(List<Sensor> pSensors, House pHouse, DateTime pNow) {
  final rRooms = <DewRoom>[];
  for (final vSensor in _indoor(pSensors, pHouse)) {
    final vLast = vSensor.last;
    if (vLast == null || pNow.difference(vLast.at) > const Duration(hours: 2)) {
      continue;
    }
    final vDew = dewPoint(vLast.temp, vLast.humidity);
    final vRoom = pHouse.placeOf(vSensor.name).room.trim();
    rRooms.add(
      DewRoom(
        name: vRoom.isEmpty ? vSensor.title : vRoom,
        dew: vDew,
        margin: vLast.temp - vDew,
        risk: condensationRisk(vLast.temp, vLast.humidity),
      ),
    );
  }

  return rRooms..sort((pA, pB) => pA.margin.compareTo(pB.margin));
}

/// Degrés-jours de chauffage : pour chaque jour, l'écart entre [pBase] et la température extérieure
/// moyenne, quand il est positif. Les jours à moins de [trendMinReadings] ÷ 2 relevés sont écartés.
class DegreeDays {
  const DegreeDays({required this.value, required this.days});

  final double value;
  final int days;
}

DegreeDays? degreeDays(List<Reading> pOutdoor, DateTime pNow, {int pDays = 30, double pBase = 18}) {
  final vFrom = DateTime(pNow.year, pNow.month, pNow.day - (pDays - 1));
  final vByDay = <DateTime, List<double>>{};
  for (final vR in pOutdoor) {
    if (!vR.at.isBefore(vFrom) && !vR.at.isAfter(pNow)) {
      vByDay.putIfAbsent(DateTime(vR.at.year, vR.at.month, vR.at.day), () => []).add(vR.temp);
    }
  }
  var vValue = 0.0;
  var vDays = 0;
  for (final vTemps in vByDay.values) {
    if (vTemps.length < trendMinReadings ~/ 2) {
      continue;
    }
    vDays++;
    final vGap = pBase - _mean(vTemps);
    if (vGap > 0) {
      vValue += vGap;
    }
  }

  return vDays == 0 ? null : DegreeDays(value: vValue, days: vDays);
}

/// Effet d'une note datée sur une pièce.
class NoteEffect {
  const NoteEffect({required this.name, required this.effect});

  final String name;
  final BeforeAfter effect;
}

/// Effet de la note du jour [pDate] sur chaque pièce où les relevés le permettent.
List<NoteEffect> noteEffects(DateTime pDate, List<Sensor> pSensors, House pHouse, DateTime pNow) =>
    [
      for (final vSensor in _indoor(pSensors, pHouse))
        if (beforeAfter(vSensor.readings, pDate, pNow: pNow) case final BeforeAfter vEffect)
          NoteEffect(
            name: pHouse.placeOf(vSensor.name).room.trim().isEmpty
                ? vSensor.title
                : pHouse.placeOf(vSensor.name).room.trim(),
            effect: vEffect,
          ),
    ];
