/// Modèle de plan tiré du croquis à main levée de la maison : pièces, clims et poêle à leur place,
/// avec des dimensions provisoires à corriger ensuite dans l'éditeur du plan. Le croquis a été relevé
/// en pixels sur la photo (le haut du schéma est le nord de la feuille) ; [_mmPerPixel] le ramène à
/// une maison d'environ quinze mètres sur huit, sans prétendre à l'exactitude.
library;

import 'house_plan.dart';
import 'plan_devices.dart';

const _mmPerPixel = 8;
const _originX = 450;
const _originY = 340;

/// Pièce ou zone du croquis, en pixels de la photo.
typedef _Box = ({int left, int top, int right, int bottom});

/// Pièces du croquis. Le séjour ouvert est une seule pièce en trois zones : cuisine, salle à manger
/// et salon ; la pièce du nord n'a pas de nom sur le papier.
const _rooms = <({String name, List<({String name, _Box box})> zones})>[
  (
    name: 'Séjour',
    zones: [
      (name: 'Cuisine', box: (left: 450, top: 665, right: 1180, bottom: 1300)),
      (name: 'Salle à manger', box: (left: 1180, top: 340, right: 1668, bottom: 860)),
      (name: 'Salon', box: (left: 1180, top: 860, right: 1740, bottom: 1300)),
    ],
  ),
  (
    name: 'Pièce à nommer',
    zones: [(name: '', box: (left: 540, top: 375, right: 1180, bottom: 665))],
  ),
  (name: 'Bureau', zones: [(name: '', box: (left: 1668, top: 340, right: 1990, bottom: 770))]),
  (name: 'Chambre 1', zones: [(name: '', box: (left: 1990, top: 340, right: 2290, bottom: 770))]),
  (name: 'Couloir', zones: [(name: '', box: (left: 1668, top: 770, right: 2290, bottom: 860))]),
  (
    name: 'Salle de bains',
    zones: [(name: '', box: (left: 1740, top: 860, right: 2100, bottom: 1300))],
  ),
  (name: 'Chambre 2', zones: [(name: '', box: (left: 2100, top: 860, right: 2290, bottom: 1300))]),
];

/// Place d'une clim sur le croquis : les mots (sans accent, en minuscules) qui reconnaissent son nom
/// et son point en pixels. Le premier appareil dont le nom les contient s'y pose.
typedef ClimSpot = ({String label, List<String> words, int x, int y});

const climSpots = <ClimSpot>[
  (label: 'Clim salon canapé', words: ['canape'], x: 1700, y: 1020),
  (label: 'Clim escalier', words: ['escalier'], x: 1640, y: 450),
  (label: 'Clim bureau', words: ['bureau'], x: 1850, y: 420),
  (label: 'Clim chambre 1', words: ['chambre 1', 'chambre1'], x: 2060, y: 420),
  (label: 'Clim chambre 2', words: ['chambre 2', 'chambre2'], x: 2200, y: 1240),
  (label: 'Clim 1', words: ['clim 1', 'clim1'], x: 650, y: 700),
  (label: 'Clim 2', words: ['clim 2', 'clim2'], x: 940, y: 700),
];

/// Point du poêle à pellets, dans le salon.
const _stove = (x: 1530, y: 1180);

int _mmX(int pPixel) => snapToGrid((pPixel - _originX) * _mmPerPixel);
int _mmY(int pPixel) => snapToGrid((pPixel - _originY) * _mmPerPixel);

String _plain(String pText) {
  const vFrom = 'àâäéèêëîïôöùûüç';
  const vTo = 'aaaeeeeiioouuuc';
  var rText = pText.toLowerCase();
  for (var vIndex = 0; vIndex < vFrom.length; vIndex++) {
    rText = rText.replaceAll(vFrom[vIndex], vTo[vIndex]);
  }

  return rText;
}

/// Ce que donne le croquis : le plan, ce qui a été posé et ce qui reste à placer à la main.
typedef SketchResult = ({HousePlan plan, int placed, List<String> missing});

/// Plan du croquis, au rez-de-chaussée. Les clims se posent là où leur nom correspond (voir
/// [climSpots]) parmi les appareils connus [pInfos] ; le poêle se pose s'il en existe un. Une pièce
/// de [pCurrent] qui porte le même nom garde ses scènes et son plafond, et les éléments dessinés qui
/// tombent dans une pièce du croquis restent ; le reste de l'ancien plan est remplacé. [missing] liste les emplacements du croquis sans appareil reconnu.
SketchResult sketchPlan(HousePlan pCurrent, List<PlanDeviceInfo> pInfos) {
  final vRooms = <PlanRoom>[
    for (final vRoom in _rooms)
      () {
        final vOld = pCurrent.roomNamed(vRoom.name);

        return PlanRoom(
          name: vRoom.name,
          floor: 0,
          zones: [
            for (final vZone in vRoom.zones)
              PlanZone(
                x: _mmX(vZone.box.left),
                y: _mmY(vZone.box.top),
                width: _mmX(vZone.box.right) - _mmX(vZone.box.left),
                depth: _mmY(vZone.box.bottom) - _mmY(vZone.box.top),
                name: vZone.name,
              ),
          ],
          scenes: vOld?.scenes ?? const [],
          ceiling: vOld?.ceiling,
        );
      }(),
  ];
  // Les meubles déjà dessinés restent s'ils tombent dans une pièce du croquis
  var rPlan = HousePlan(
    backdrop: pCurrent.backdrop,
    rooms: vRooms,
    items: [
      for (final vItem in pCurrent.items)
        if (vRooms.any((pRoom) => pRoom.floor == vItem.floor && pRoom.touches(vItem.x, vItem.y)))
          vItem,
    ],
  );
  final vUsed = <String>{};
  final rMissing = <String>[];
  var rPlaced = 0;

  for (final vSpot in climSpots) {
    final vInfo = pInfos.where((pInfo) {
      final vIsClim = pInfo.kind == PlanDeviceKind.clim || pInfo.kind == PlanDeviceKind.onecta;

      return vIsClim &&
          !vUsed.contains('${pInfo.kind.name}:${pInfo.ref}') &&
          vSpot.words.any(_plain(pInfo.name).contains);
    }).firstOrNull;
    if (vInfo == null) {
      rMissing.add(vSpot.label);
      continue;
    }
    vUsed.add('${vInfo.kind.name}:${vInfo.ref}');
    rPlan = placeDeviceOn(
      rPlan,
      vInfo.kind,
      vInfo.ref,
      floor: 0,
      x: _mmX(vSpot.x),
      y: _mmY(vSpot.y),
    ).$1;
    rPlaced++;
  }
  final vStove = pInfos.where((pInfo) => pInfo.kind == PlanDeviceKind.stove).firstOrNull;
  if (vStove != null) {
    rPlan = placeDeviceOn(
      rPlan,
      PlanDeviceKind.stove,
      vStove.ref,
      floor: 0,
      x: _mmX(_stove.x),
      y: _mmY(_stove.y),
    ).$1;
    rPlaced++;
  } else {
    rMissing.add('Poêle');
  }

  return (plan: rPlan, placed: rPlaced, missing: rMissing);
}
