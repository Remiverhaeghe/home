import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../logic/reading.dart';
import 'ac_controller.dart';
import 'onecta_controller.dart';
import 'pellet_controller.dart';
import 'relay_controller.dart';

/// Référence du poêle dans le plan : il n'y en a qu'un.
const stovePlanRef = 'poele';

/// Tous les appareils qu'on peut poser sur le plan, avec leur dernier état connu.
List<PlanDeviceInfo> planDeviceInfos({
  List<Sensor> sensors = const [],
  AcController? ac,
  OnectaController? onecta,
  PelletController? pellet,
  RelayController? relays,
}) {
  final vControls = ac?.controls ?? const {};

  return [
    for (final vSensor in sensors)
      PlanDeviceInfo(
        kind: PlanDeviceKind.sensor,
        ref: vSensor.name,
        name: vSensor.title,
        temp: vSensor.last?.temp,
        humidity: vSensor.last?.humidity,
      ),
    for (final vUnit in ac?.units ?? const [])
      PlanDeviceInfo(
        kind: PlanDeviceKind.clim,
        ref: vUnit.host,
        name: vUnit.name,
        on: vControls[vUnit.host]?.power,
        target: vControls[vUnit.host]?.setpointDegrees,
      ),
    for (final vClim in onecta?.clims ?? const [])
      PlanDeviceInfo(
        kind: PlanDeviceKind.onecta,
        ref: vClim.key,
        name: vClim.name,
        on: vClim.online ? vClim.on : null,
        temp: vClim.roomTemp,
        target: vClim.setpoint,
      ),
    if (pellet?.stove != null)
      PlanDeviceInfo(
        kind: PlanDeviceKind.stove,
        ref: stovePlanRef,
        name: pellet!.stove!.name,
        on: pellet.state?.isOn,
        temp: pellet.state?.roomC,
        target: pellet.state?.targetC,
      ),
    for (final vButton in relays?.buttons ?? const [])
      PlanDeviceInfo(
        kind: PlanDeviceKind.relay,
        ref: vButton.name,
        name: vButton.name,
        relayKind: vButton.kind,
      ),
  ];
}
