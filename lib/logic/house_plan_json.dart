/// Lecture et écriture de `plan-maison.json`, séparées du modèle du plan (`house_plan.dart`, qui les
/// réexporte pour que les appelants n'importent qu'un seul fichier).
library;

import 'dart:convert';

import 'house_plan.dart';
import 'plan_backdrop.dart';
import 'plan_items.dart';
import 'plan_scenes.dart';
import 'room_ceiling.dart';

Map<String, Object?> _zoneJson(PlanZone pZone) => {
  'x': pZone.x,
  'y': pZone.y,
  'width': pZone.width,
  'depth': pZone.depth,
  if (pZone.name.isNotEmpty) 'name': pZone.name,
};

/// Contenu de `plan-maison.json`.
String housePlanJson(HousePlan pPlan) => const JsonEncoder.withIndent('  ').convert({
  'version': planFileVersion,
  'rooms': [
    for (final vRoom in pPlan.rooms)
      {
        'name': vRoom.name,
        'floor': vRoom.floor,
        'zones': [for (final vZone in vRoom.zones) _zoneJson(vZone)],
        if (vRoom.scenes.isNotEmpty) 'scenes': scenesJson(vRoom.scenes),
        if (vRoom.ceiling != null) 'ceiling': ceilingJson(vRoom.ceiling!),
      },
  ],
  'devices': [
    for (final vDevice in pPlan.devices)
      {
        'kind': vDevice.kind.name,
        'ref': vDevice.ref,
        'floor': vDevice.floor,
        'x': vDevice.x,
        'y': vDevice.y,
      },
  ],
  if (pPlan.items.isNotEmpty) 'items': [for (final vItem in pPlan.items) itemJson(vItem)],
  if (pPlan.backdrop != null) 'backdrop': backdropJson(pPlan.backdrop!),
});

/// Relit le fichier. Un fichier abîmé donne un plan vide ; une pièce sans nom, sans zone valide ou
/// en double est ignorée, de même qu'un appareil inconnu ou posé hors de toute pièce.
HousePlan parseHousePlan(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return const HousePlan();
  }
  if (vRoot is! Map<String, dynamic>) {
    return const HousePlan();
  }
  var rPlan = const HousePlan();
  final vRawRooms = vRoot['rooms'];
  if (vRawRooms is List) {
    for (final vRaw in vRawRooms) {
      if (vRaw is! Map<String, dynamic>) {
        continue;
      }
      final vName = vRaw['name'];
      final vFloor = vRaw['floor'];
      final vRawZones = vRaw['zones'];
      if (vName is! String ||
          vName.trim().isEmpty ||
          vFloor is! int ||
          vRawZones is! List ||
          rPlan.roomNamed(vName.trim()) != null) {
        continue;
      }
      final vZones = <PlanZone>[];
      for (final vRawZone in vRawZones) {
        if (vRawZone is! Map<String, dynamic>) {
          continue;
        }
        final vX = vRawZone['x'];
        final vY = vRawZone['y'];
        final vWidth = vRawZone['width'];
        final vDepth = vRawZone['depth'];
        if (vX is int &&
            vY is int &&
            vWidth is int &&
            vDepth is int &&
            validSide(vWidth) &&
            validSide(vDepth)) {
          vZones.add(
            PlanZone(
              x: vX,
              y: vY,
              width: vWidth,
              depth: vDepth,
              name: vRawZone['name'] is String ? vRawZone['name'] as String : '',
            ),
          );
        }
      }
      if (vZones.isNotEmpty) {
        rPlan = rPlan.copyWith(
          rooms: [
            ...rPlan.rooms,
            PlanRoom(
              name: vName.trim(),
              floor: vFloor,
              zones: vZones,
              scenes: parseScenes(vRaw['scenes']),
              ceiling: ceilingFromJson(vRaw['ceiling']),
            ),
          ],
        );
      }
    }
  }
  final vRawDevices = vRoot['devices'];
  if (vRawDevices is List) {
    for (final vRaw in vRawDevices) {
      if (vRaw is! Map<String, dynamic>) {
        continue;
      }
      final vKind = PlanDeviceKind.values.where((pKind) => pKind.name == vRaw['kind']).firstOrNull;
      final vRef = vRaw['ref'];
      final vFloor = vRaw['floor'];
      final vX = vRaw['x'];
      final vY = vRaw['y'];
      if (vKind == null || vRef is! String || vFloor is! int || vX is! int || vY is! int) {
        continue;
      }
      if (rPlan.roomAt(vFloor, vX, vY) == null) {
        continue;
      }
      rPlan = rPlan.copyWith(
        devices: [
          for (final vOther in rPlan.devices)
            if (!vOther.isSame(vKind, vRef)) vOther,
          PlacedDevice(kind: vKind, ref: vRef, floor: vFloor, x: vX, y: vY),
        ],
      );
    }
  }

  return rPlan.copyWith(
    items: parseItems(vRoot['items']),
    backdrop: parseBackdrop(vRoot['backdrop']),
  );
}
