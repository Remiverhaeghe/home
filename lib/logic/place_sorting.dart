/// Capteurs à ranger : ceux dont on ne sait pas encore dans quelle pièce ils sont (ni dehors).
library;

import 'house.dart';

/// Noms des capteurs de [pNames] sans pièce ni mention « dehors », dans l'ordre donné.
List<String> sensorsToSort(Iterable<String> pNames, House pHouse) => [
  for (final vName in pNames)
    if (pHouse.placeOf(vName).room.trim().isEmpty && !pHouse.placeOf(vName).outdoor) vName,
];

/// L'emplacement de [pCurrent] rangé dans [pRoom], au niveau [pFloor] s'il est dit ; les autres
/// champs (hauteur, surface, décalage…) sont gardés.
SensorPlace placedIn(SensorPlace pCurrent, String pRoom, {int? pFloor}) => SensorPlace(
  room: pRoom.trim(),
  floor: pFloor ?? pCurrent.floor,
  ceiling: pCurrent.ceiling,
  area: pCurrent.area,
  spot: pCurrent.spot,
  offset: pCurrent.offset,
  frostAt: pCurrent.frostAt,
  humidityAt: pCurrent.humidityAt,
);

/// L'emplacement de [pCurrent] marqué « dehors ».
SensorPlace placedOutdoors(SensorPlace pCurrent) => SensorPlace(
  outdoor: true,
  offset: pCurrent.offset,
  frostAt: pCurrent.frostAt,
  humidityAt: pCurrent.humidityAt,
);
