import 'dart:convert';

import 'house_plan.dart';
import 'rooms.dart';

/// Bornes de l'échelle de couleurs, en °C : les mêmes que celles du plan dans l'appli
/// (`plan_heat.dart`), un test le vérifie.
const planWidgetMin = 14.0;
const planWidgetMax = 28.0;

/// Couleur d'une pièce sans relevé : gris sombre.
const planWidgetNoReading = 0xFF3A3A3F;

const _cold = [0x64, 0xB5, 0xF6];
const _warm = [0xFF, 0xB3, 0x00];

/// Couleur ARGB d'une pièce selon sa température : bleu au froid, ambre au chaud.
int planWidgetColor(double pCelsius) {
  final vShare = ((pCelsius - planWidgetMin) / (planWidgetMax - planWidgetMin)).clamp(0.0, 1.0);
  final vChannels = [
    for (var vIndex = 0; vIndex < 3; vIndex++)
      (_cold[vIndex] + (_warm[vIndex] - _cold[vIndex]) * vShare).round(),
  ];

  return 0xFF000000 | (vChannels[0] << 16) | (vChannels[1] << 8) | vChannels[2];
}

/// Étage que montre le widget : celui qui compte le plus de pièces avec un relevé, le plus bas en
/// cas d'égalité. Null quand aucune pièce du plan n'a de relevé.
int? planWidgetFloor(HousePlan pPlan, List<RoomStatus> pRooms) {
  final vWithReading = {for (final vRoom in pRooms) vRoom.room};
  final vCounts = <int, int>{};
  for (final vRoom in pPlan.rooms) {
    if (vWithReading.contains(vRoom.name)) {
      vCounts[vRoom.floor] = (vCounts[vRoom.floor] ?? 0) + 1;
    }
  }
  if (vCounts.isEmpty) {
    return null;
  }
  final vFloors = vCounts.keys.toList()..sort();

  return vFloors.reduce((pBest, pFloor) => vCounts[pFloor]! > vCounts[pBest]! ? pFloor : pBest);
}

/// Contenu de `plan-widget.json`, lu par le widget Android du plan : chaque étage qui a une pièce
/// relevée (`etages`), avec les pièces, leurs zones (en mm, repère de l'étage), leur température et
/// la couleur déjà calculée. `defaut` est la place dans `etages` de l'étage montré tant que
/// l'utilisateur n'en a pas choisi un d'un toucher. Le widget ne fait que dessiner. Renvoie null
/// s'il n'y a rien à montrer.
String? planWidgetJson(HousePlan pPlan, List<RoomStatus> pRooms, DateTime pNow) {
  final vDefault = planWidgetFloor(pPlan, pRooms);
  if (vDefault == null) {
    return null;
  }
  final vByName = {for (final vRoom in pRooms) vRoom.room: vRoom};
  final vFloors = [
    for (final vFloor in pPlan.floors)
      if (pPlan.roomsOn(vFloor).any((pRoom) => vByName.containsKey(pRoom.name))) vFloor,
  ];

  return jsonEncode({
    'at': pNow.toIso8601String(),
    'defaut': vFloors.indexOf(vDefault),
    'etages': [
      for (final vFloor in vFloors)
        {
          'etage': vFloor,
          'pieces': [
            for (final vRoom in pPlan.roomsOn(vFloor))
              {
                'nom': vRoom.name,
                'temp': vByName[vRoom.name] == null
                    ? null
                    : double.parse(vByName[vRoom.name]!.temp.toStringAsFixed(1)),
                'couleur': vByName[vRoom.name] == null
                    ? planWidgetNoReading
                    : planWidgetColor(vByName[vRoom.name]!.temp),
                'zones': [
                  for (final vZone in vRoom.zones) [vZone.x, vZone.y, vZone.width, vZone.depth],
                ],
              },
          ],
        },
    ],
  });
}
