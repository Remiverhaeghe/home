/// Mesures posées sur un étage pour le champ de chaleur : un point par capteur placé sur le plan,
/// et, pour une pièce qui a une température mais aucun capteur posé, un point au centre de sa
/// première zone.
library;

import 'heat_field.dart';
import 'house.dart';
import 'house_plan.dart';
import 'reading.dart';
import 'rooms.dart';

/// Points du champ d'un étage et nombre de capteurs réellement posés sur le plan.
typedef HeatPoints = ({List<HeatPoint> points, int placed});

HeatPoints heatPointsOf({
  required HousePlan plan,
  required int floor,
  required List<Sensor> sensors,
  required House house,
}) {
  final rPoints = <HeatPoint>[];
  final vCovered = <String>{};
  for (final vDevice in plan.devices) {
    if (vDevice.kind != PlanDeviceKind.sensor || vDevice.floor != floor) {
      continue;
    }
    final vReading = sensors.where((pSensor) => pSensor.name == vDevice.ref).firstOrNull?.last;
    final vRoom = plan.roomOf(vDevice);
    if (vReading == null || vRoom == null) {
      continue;
    }
    rPoints.add(HeatPoint(x: vDevice.x, y: vDevice.y, temp: vReading.temp, room: vRoom.name));
    vCovered.add(vRoom.name);
  }
  final rPlaced = rPoints.length;
  final vTemps = {for (final vStatus in roomStatuses(sensors, house)) vStatus.room: vStatus.temp};
  for (final vRoom in plan.roomsOn(floor)) {
    final vTemp = vTemps[vRoom.name];
    if (vTemp == null || vCovered.contains(vRoom.name)) {
      continue;
    }
    final vZone = vRoom.zones.first;
    rPoints.add(
      HeatPoint(
        x: vZone.x + vZone.width ~/ 2,
        y: vZone.y + vZone.depth ~/ 2,
        temp: vTemp,
        room: vRoom.name,
      ),
    );
  }

  return (points: rPoints, placed: rPlaced);
}
