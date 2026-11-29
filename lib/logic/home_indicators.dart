/// Indicateurs de l'accueil : quatre chiffres au plus, au choix de l'utilisateur, calculés sur les
/// derniers relevés des capteurs de la maison (le dehors n'entre pas dans les moyennes).
library;

import 'house.dart';
import 'reading.dart';

enum HomeIndicator { coldest, warmest, mostHumid, average, silent, nextMin }

/// Nombre d'indicateurs affichables à la fois.
const maxIndicators = 4;

/// Un relevé plus vieux n'est pas une mesure du moment.
const indicatorFreshness = Duration(hours: 6);

/// Au-delà de ce silence, un capteur compte parmi les muets de l'indicateur.
const indicatorSilence = Duration(hours: 24);

/// Valeur d'un indicateur : un nombre (température, humidité ou compte) et le capteur concerné, ou
/// rien quand aucune mesure récente ne permet de le dire.
class IndicatorValue {
  const IndicatorValue({required this.kind, this.value, this.sensor});

  final HomeIndicator kind;
  final double? value;

  /// Capteur qui porte la valeur (le plus froid, le plus chaud, le plus humide), sinon null.
  final Sensor? sensor;
}

bool _isFresh(Sensor pSensor, DateTime pNow) {
  final vLast = pSensor.last;

  return vLast != null && pNow.difference(vLast.at) <= indicatorFreshness;
}

/// Valeurs des indicateurs choisis, dans l'ordre du choix et au plus [maxIndicators].
List<IndicatorValue> indicatorValues(
  List<HomeIndicator> pChosen,
  List<Sensor> pSensors,
  House pHouse,
  DateTime pNow, {
  List<Reading> pForecast = const [],
}) {
  final vInside = [
    for (final vSensor in pSensors)
      if (!pHouse.placeOf(vSensor.name).outdoor && _isFresh(vSensor, pNow)) vSensor,
  ];
  Sensor? best(double Function(Sensor) pKey, {required bool pHighest}) {
    Sensor? rBest;
    for (final vSensor in vInside) {
      if (rBest == null || (pHighest ? pKey(vSensor) > pKey(rBest) : pKey(vSensor) < pKey(rBest))) {
        rBest = vSensor;
      }
    }

    return rBest;
  }

  double temp(Sensor pSensor) => pSensor.last!.temp;
  double humidity(Sensor pSensor) => pSensor.last!.humidity;

  return [
    for (final vKind in pChosen.take(maxIndicators))
      switch (vKind) {
        HomeIndicator.coldest => () {
          final vSensor = best(temp, pHighest: false);

          return IndicatorValue(
            kind: vKind,
            value: vSensor == null ? null : temp(vSensor),
            sensor: vSensor,
          );
        }(),
        HomeIndicator.warmest => () {
          final vSensor = best(temp, pHighest: true);

          return IndicatorValue(
            kind: vKind,
            value: vSensor == null ? null : temp(vSensor),
            sensor: vSensor,
          );
        }(),
        HomeIndicator.mostHumid => () {
          final vSensor = best(humidity, pHighest: true);

          return IndicatorValue(
            kind: vKind,
            value: vSensor == null ? null : humidity(vSensor),
            sensor: vSensor,
          );
        }(),
        HomeIndicator.average => IndicatorValue(
          kind: vKind,
          value: vInside.isEmpty
              ? null
              : vInside.fold<double>(0, (pSum, pSensor) => pSum + temp(pSensor)) / vInside.length,
        ),
        HomeIndicator.nextMin => () {
          final vTemps = [
            for (final vReading in pForecast)
              if (!vReading.at.isBefore(pNow) &&
                  vReading.at.isBefore(pNow.add(const Duration(hours: 24))))
                vReading.temp,
          ];

          return IndicatorValue(
            kind: vKind,
            value: vTemps.isEmpty ? null : vTemps.reduce((pA, pB) => pA < pB ? pA : pB),
          );
        }(),
        HomeIndicator.silent => IndicatorValue(
          kind: vKind,
          value: pSensors
              .where((pSensor) {
                final vLast = pSensor.last;

                return vLast != null && pNow.difference(vLast.at) > indicatorSilence;
              })
              .length
              .toDouble(),
        ),
      },
  ];
}
