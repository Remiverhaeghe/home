import '../logic/device_alerts.dart';
import '../logic/house.dart';
import '../logic/probes.dart';
import '../logic/reading.dart';
import 'ac_controller.dart';
import 'pellet_controller.dart';

/// Ce que Home sait de chaque clim et du poêle, pour les alertes d'appareils et le diagnostic. Le
/// capteur d'une clim est celui auquel elle est liée ; celui du poêle, un capteur de sa pièce qui
/// n'est pas posé contre une source de chaleur.
List<DeviceStatus> deviceStatuses({
  required AcController pAc,
  PelletController? pPellet,
  required List<Sensor> pSensors,
  required House pHouse,
  required DateTime pNow,
}) {
  List<Reading> readingsOf(String? pName) => [
    for (final vSensor in pSensors)
      if (vSensor.name == pName) ...vSensor.readings,
  ];
  final rDevices = <DeviceStatus>[];
  for (final vUnit in pAc.units) {
    final vStatus = pAc.statusOf(vUnit.host);
    rDevices.add(
      DeviceStatus(
        name: vUnit.name,
        isStove: false,
        on: vStatus?.state?.control.power ?? false,
        todayHours: pAc.runs.logOf(vUnit.host).hoursOver(1, pNow),
        reachable: !(vStatus?.failed ?? false),
        roomReadings: readingsOf(vUnit.sensorName),
      ),
    );
  }
  final vStove = pPellet?.stove;
  if (pPellet != null && vStove != null) {
    final vRoom = pHouse.placeOf(stoveProbeId).room.trim();
    String? vSensorName;
    if (vRoom.isNotEmpty) {
      for (final vSensor in pSensors) {
        final vPlace = pHouse.placeOf(vSensor.name);
        if (vPlace.room.trim() == vRoom && vPlace.spot != SensorSpot.heat) {
          vSensorName = vSensor.name;
          break;
        }
      }
    }
    rDevices.add(
      DeviceStatus(
        name: vStove.name,
        isStove: true,
        on: pPellet.state?.isOn ?? false,
        todayHours: pPellet.runs.hoursOver(1, pNow),
        roomReadings: readingsOf(vSensorName),
      ),
    );
  }

  return rDevices;
}
