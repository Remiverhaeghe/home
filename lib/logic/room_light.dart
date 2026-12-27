/// Un feu par pièce : température et humidité d'un coup d'œil, vert, orange ou rouge.
library;

import 'rooms.dart';

enum RoomLight { good, watch, bad }

/// Plage de température jugée bonne, en °C.
const goodTempMin = 18.0;
const goodTempMax = 24.0;

/// Au-delà de cette marge hors de la plage bonne, la température est mauvaise : en °C.
const badTempMargin = 2.0;

/// Au-delà de cette marge hors de la plage d'humidité, l'humidité est mauvaise : en points de %.
const badHumidityMargin = 10.0;

RoomLight _worst(RoomLight pA, RoomLight pB) => pA.index >= pB.index ? pA : pB;

/// Feu de la température seule.
RoomLight tempLight(double pTemp) {
  if (pTemp >= goodTempMin && pTemp <= goodTempMax) {
    return RoomLight.good;
  }

  return pTemp < goodTempMin - badTempMargin || pTemp > goodTempMax + badTempMargin
      ? RoomLight.bad
      : RoomLight.watch;
}

/// Feu de l'humidité seule, d'après la plage voulue de la pièce.
RoomLight humidityLight(RoomStatus pRoom) {
  final vGap = pRoom.humidity < pRoom.range.min
      ? pRoom.range.min - pRoom.humidity
      : pRoom.humidity > pRoom.range.max
      ? pRoom.humidity - pRoom.range.max
      : 0.0;
  if (vGap == 0) {
    return RoomLight.good;
  }

  return vGap > badHumidityMargin ? RoomLight.bad : RoomLight.watch;
}

/// Feu de la pièce : le pire de la température et de l'humidité.
RoomLight roomLight(RoomStatus pRoom) => _worst(tempLight(pRoom.temp), humidityLight(pRoom));
