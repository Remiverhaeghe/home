import 'package:flutter/foundation.dart';

import '../logic/daikin.dart';
import '../logic/house.dart';
import '../logic/house_plan.dart';
import '../logic/onecta.dart';
import '../logic/plan_devices.dart';
import '../logic/plan_scenes.dart';
import '../logic/relay.dart';
import '../logic/reading.dart';
import '../logic/temp_origin.dart';
import 'ac_controller.dart';
import 'onecta_controller.dart';
import 'pellet_controller.dart';
import 'relay_controller.dart';

/// Référence du poêle dans le plan : il n'y en a qu'un.
const stovePlanRef = 'poele';

/// Pièce d'un capteur d'après son emplacement ; null s'il est dehors ou sans pièce.
String? _roomOf(House pHouse, String pSensor) {
  final vPlace = pHouse.placeOf(pSensor);

  return vPlace.outdoor || vPlace.room.trim().isEmpty ? null : vPlace.room.trim();
}

/// Tous les appareils qu'on peut poser sur le plan, avec leur dernier état connu.
List<PlanDeviceInfo> planDeviceInfos({
  List<Sensor> sensors = const [],
  AcController? ac,
  OnectaController? onecta,
  PelletController? pellet,
  RelayController? relays,
  House house = const House(),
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
        room: _roomOf(house, vSensor.name),
        tempSource: vSensor.last == null ? null : TempSource.sensor,
        tempModel: sensorModel(vSensor.name),
        tempAt: vSensor.last?.at,
      ),
    for (final vUnit in ac?.units ?? const [])
      PlanDeviceInfo(
        kind: PlanDeviceKind.clim,
        ref: vUnit.host,
        name: vUnit.name,
        on: vControls[vUnit.host]?.power,
        temp: ac?.statusOf(vUnit.host)?.state?.sensors.indoorTemp,
        target: vControls[vUnit.host]?.setpointDegrees,
        tempSource: TempSource.climProbe,
        tempAt: ac?.readAtOf(vUnit.host),
        room: vUnit.sensorName == null ? null : _roomOf(house, vUnit.sensorName!),
      ),
    for (final vClim in onecta?.clims ?? const [])
      PlanDeviceInfo(
        kind: PlanDeviceKind.onecta,
        ref: vClim.key,
        name: vClim.name,
        on: vClim.online ? vClim.on : null,
        temp: vClim.roomTemp,
        target: vClim.setpoint,
        tempSource: TempSource.climProbe,
        tempAt: onecta?.lastPoll,
      ),
    if (pellet?.stove != null)
      PlanDeviceInfo(
        kind: PlanDeviceKind.stove,
        ref: stovePlanRef,
        name: pellet!.stove!.name,
        on: pellet.state?.isOn,
        temp: pellet.state?.roomC,
        target: pellet.state?.targetC,
        tempSource: TempSource.stove,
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

/// Commandes que le plan envoie aux appareils, par les mêmes contrôleurs que leurs écrans : budget
/// Onecta, lecture seule et pauses entre deux appuis y restent donc respectés.
class PlanCommands {
  const PlanCommands({this.ac, this.onecta, this.pellet, this.relays});

  final AcController? ac;
  final OnectaController? onecta;
  final PelletController? pellet;
  final RelayController? relays;

  OnectaClim? _clim(PlanDeviceInfo pInfo) =>
      onecta?.clims.where((pClim) => pClim.key == pInfo.ref).firstOrNull;

  RelayButton? _button(PlanDeviceInfo pInfo) =>
      relays?.buttons.where((pButton) => pButton.name == pInfo.ref).firstOrNull;

  bool _known(PlanDeviceInfo pInfo) => switch (pInfo.kind) {
    PlanDeviceKind.clim => ac != null,
    PlanDeviceKind.onecta => _clim(pInfo) != null,
    PlanDeviceKind.stove => pellet != null,
    _ => false,
  };

  /// Marche et arrêt, seulement quand l'état de l'appareil est connu.
  bool canPower(PlanDeviceInfo pInfo) => pInfo.on != null && _known(pInfo);

  bool canSetpoint(PlanDeviceInfo pInfo) => pInfo.target != null && _known(pInfo);

  bool canPress(PlanDeviceInfo pInfo) =>
      pInfo.kind == PlanDeviceKind.relay && _button(pInfo) != null;

  /// Pas d'un appui sur « + » ou « − ».
  double stepOf(PlanDeviceInfo pInfo) => _clim(pInfo)?.step ?? 0.5;

  Future<bool> power(PlanDeviceInfo pInfo, {required bool on}) async => switch (pInfo.kind) {
    PlanDeviceKind.clim => await ac!.setPower(pInfo.ref, pOn: on),
    PlanDeviceKind.onecta => await onecta!.setPower(_clim(pInfo)!, pOn: on),
    PlanDeviceKind.stove => await pellet!.setPower(pOn: on) == PelletResult.done,
    _ => false,
  };

  Future<bool> setpoint(PlanDeviceInfo pInfo, double pValue) async => switch (pInfo.kind) {
    PlanDeviceKind.clim => await ac!.setSetpoint(pInfo.ref, pValue),
    PlanDeviceKind.onecta => await onecta!.setSetpoint(_clim(pInfo)!, pValue),
    PlanDeviceKind.stove => await pellet!.setTarget(pValue) == PelletResult.done,
    _ => false,
  };

  /// Allume l'appareil puis règle sa consigne, d'un seul geste. Faux si l'allumage échoue ; la
  /// consigne refusée après un allumage réussi échoue aussi, pour que l'écran le dise.
  Future<bool> turnOn(PlanDeviceInfo pInfo, double pValue) async {
    if (!await power(pInfo, on: true)) {
      return false;
    }

    return await setpoint(pInfo, pValue);
  }

  Future<PressResult> press(PlanDeviceInfo pInfo) => relays!.press(_button(pInfo)!);

  /// Allume ou éteint chaque appareil de la liste, l'un après l'autre (le budget Onecta et les
  /// pauses de chaque contrôleur s'appliquent). Renvoie le nombre de commandes qui ont échoué.
  Future<int> powerAll(List<PlanDeviceInfo> pInfos, {required bool on}) async {
    var rFailed = 0;
    for (final vInfo in pInfos) {
      if (canPower(vInfo) && !await power(vInfo, on: on)) {
        rFailed++;
      }
    }

    return rFailed;
  }

  /// « Tout mettre en marche » : allume chaque clim de la liste en chauffage à [pValue]. Le poêle
  /// et les relais ne sont pas touchés. Renvoie le nombre de clims dont une commande a échoué.
  Future<int> heatAll(List<PlanDeviceInfo> pInfos, double pValue) async {
    var rFailed = 0;
    for (final vInfo in pInfos) {
      if (!canPower(vInfo)) {
        continue;
      }
      final vOk = switch (vInfo.kind) {
        PlanDeviceKind.clim =>
          await ac!.setPower(vInfo.ref, pOn: true) &&
              await ac!.setMode(vInfo.ref, DaikinMode.heat) &&
              await ac!.setSetpoint(vInfo.ref, pValue),
        PlanDeviceKind.onecta =>
          await onecta!.setPower(_clim(vInfo)!, pOn: true) &&
              await onecta!.setMode(_clim(vInfo)!, OnectaMode.heating) &&
              await onecta!.setSetpoint(_clim(vInfo)!, pValue),
        _ => true,
      };
      if (!vOk) {
        rFailed++;
      }
    }

    return rFailed;
  }

  /// Règle la consigne de chaque appareil de la liste. Renvoie le nombre de commandes échouées.
  Future<int> setpointAll(List<PlanDeviceInfo> pInfos, double pValue) async {
    var rFailed = 0;
    for (final vInfo in pInfos) {
      if (canSetpoint(vInfo) && !await setpoint(vInfo, pValue)) {
        rFailed++;
      }
    }

    return rFailed;
  }
}

/// Joue une scène sur les appareils d'une pièce : une scène qui allume met les clims en marche puis
/// règle leur consigne ; une scène qui éteint arrête les clims et le poêle en marche. Renvoie le
/// nombre de commandes échouées. Les Velux et le garage n'en font jamais partie.
Future<int> runScene(PlanCommands pCommands, List<PlanDeviceInfo> pInfos, PlanScene pScene) async {
  if (!pScene.on) {
    return pCommands.powerAll([
      for (final vInfo in runningHeaters(pInfos))
        if (pCommands.canPower(vInfo)) vInfo,
    ], on: false);
  }
  final vClims = [
    for (final vInfo in climsOf(pInfos))
      if (pCommands.canPower(vInfo)) vInfo,
  ];
  var rFailed = await pCommands.powerAll(vClims, on: true);
  if (pScene.setpoint != null) {
    rFailed += await pCommands.setpointAll(vClims, pScene.setpoint!);
  }

  return rFailed;
}

/// Joue une scène sur les appareils posés dans la pièce [pRoom] du plan.
Future<int> runRoomScene(
  PlanCommands pCommands,
  HousePlan pPlan,
  List<PlanDeviceInfo> pInfos,
  String pRoom,
  PlanScene pScene,
) {
  final vInRoom = [
    for (final vDevice in pPlan.devicesIn(pRoom))
      if (infoOf(pInfos, vDevice) != null) infoOf(pInfos, vDevice)!,
  ];

  return runScene(pCommands, vInRoom, pScene);
}

/// Tout ce dont le plan a besoin des autres écrans : la liste des appareils, ce qui la fait changer
/// et les commandes.
class PlanDevicesLink {
  const PlanDevicesLink({required this.infos, this.live, this.commands = const PlanCommands()});

  final List<PlanDeviceInfo> Function() infos;
  final Listenable? live;
  final PlanCommands commands;
}
