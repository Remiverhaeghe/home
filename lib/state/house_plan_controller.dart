import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../logic/house.dart';
import '../logic/house_plan.dart';
import '../logic/plan_backdrop_ops.dart';
import '../logic/plan_devices.dart';
import '../logic/plan_item_ops.dart';
import '../logic/plan_items.dart';
import '../logic/plan_sketch.dart';
import '../logic/plan_scenes.dart';
import '../logic/room_ceiling.dart';
import '../storage/house_plan_store.dart';

/// Plan de la maison : pièces, zones et appareils posés. Tant que rien n'est enregistré, le plan
/// est tiré des pièces déjà saisies ([planFromHouse]) et ne s'écrit qu'à la première modification.
class HousePlanController extends ChangeNotifier {
  HousePlanController(this._store);

  final HousePlanStore _store;
  var _plan = const HousePlan();

  Uint8List? _backdropImage;

  HousePlan get plan => _plan;

  /// Image de fond du plan, null quand il n'y en a pas.
  Uint8List? get backdropImage => _plan.backdrop == null ? null : _backdropImage;

  Future<void> load({House seed = const House()}) async {
    _plan = await _store.load() ?? planFromHouse(seed);
    _backdropImage = await _store.loadBackdrop();
    notifyListeners();
  }

  Future<void> _save() async {
    await _store.save(_plan);
    notifyListeners();
  }

  /// Pose une image sous le plan de l'étage ; [pAspect] est sa hauteur divisée par sa largeur.
  Future<void> setBackdrop(Uint8List pBytes, double pAspect, {required int floor}) async {
    await _store.saveBackdrop(pBytes);
    _backdropImage = pBytes;
    _plan = setBackdropIn(_plan, floor: floor, aspect: pAspect);
    await _save();
  }

  Future<void> moveBackdrop(int pDx, int pDy) async {
    _plan = moveBackdropIn(_plan, pDx, pDy);
    await _save();
  }

  Future<PlanProblem?> resizeBackdrop(int pWidth) async {
    final vResult = resizeBackdropIn(_plan, pWidth);
    if (vResult.$2 == null) {
      _plan = vResult.$1;
      await _save();
    }

    return vResult.$2;
  }

  Future<void> setBackdropOpacity(double pOpacity) async {
    _plan = opacityBackdropIn(_plan, pOpacity);
    await _save();
  }

  Future<void> fitBackdrop() async {
    _plan = fitBackdropIn(_plan);
    await _save();
  }

  Future<void> clearBackdrop() async {
    await _store.saveBackdrop(null);
    _backdropImage = null;
    _plan = clearBackdropIn(_plan);
    await _save();
  }

  Future<PlanProblem?> _apply((HousePlan, PlanProblem?) pResult) async {
    if (pResult.$2 != null) {
      return pResult.$2;
    }
    _plan = pResult.$1;
    await _store.save(_plan);
    notifyListeners();

    return null;
  }

  /// Remplace le plan par le croquis de la maison (voir `sketchPlan`) ; les appareils dont le nom
  /// correspond y sont posés.
  Future<SketchResult> loadSketch(List<PlanDeviceInfo> pInfos) async {
    final rResult = sketchPlan(_plan, pInfos);
    _plan = rResult.plan;
    await _store.save(_plan);
    notifyListeners();

    return rResult;
  }

  Future<PlanProblem?> addRoom({
    required String name,
    required int floor,
    required int width,
    required int depth,
  }) => _apply(addRoomTo(_plan, name: name, floor: floor, width: width, depth: depth));

  Future<PlanProblem?> renameRoom(String pFrom, String pTo) =>
      _apply(renameRoomIn(_plan, pFrom, pTo));

  Future<void> removeRoom(String pName) async {
    _plan = removeRoomFrom(_plan, pName);
    await _store.save(_plan);
    notifyListeners();
  }

  /// Déplace la pièce de [pDx], [pDy] millimètres, collée aux voisines ; refusé si elle les
  /// chevauche.
  Future<PlanProblem?> moveRoom(String pName, int pDx, int pDy) {
    final vSnap = snapMove(_plan, pName, pDx, pDy);

    return _apply(moveRoomIn(_plan, pName, vSnap.dx, vSnap.dy));
  }

  Future<PlanProblem?> resizeZone(String pName, int pIndex, int pWidth, int pDepth) =>
      _apply(resizeZoneIn(_plan, pName, pIndex, pWidth, pDepth));

  Future<PlanProblem?> addZone(
    String pName, {
    required String zoneName,
    required int width,
    required int depth,
  }) => _apply(addZoneTo(_plan, pName, zoneName: zoneName, width: width, depth: depth));

  Future<PlanProblem?> removeZone(String pName, int pIndex) =>
      _apply(removeZoneFrom(_plan, pName, pIndex));

  Future<void> renameZone(String pName, int pIndex, String pZoneName) async {
    _plan = renameZoneIn(_plan, pName, pIndex, pZoneName);
    await _store.save(_plan);
    notifyListeners();
  }

  Future<PlanProblem?> placeDevice(
    PlanDeviceKind pKind,
    String pRef, {
    required int floor,
    required int x,
    required int y,
  }) => _apply(placeDeviceOn(_plan, pKind, pRef, floor: floor, x: x, y: y));

  Future<void> removeDevice(PlanDeviceKind pKind, String pRef) async {
    _plan = removeDeviceFrom(_plan, pKind, pRef);
    await _store.save(_plan);
    notifyListeners();
  }

  /// Pose un meuble, une ouverture ou un équipement ; sans point, il va au premier emplacement de
  /// l'étage (voir `itemDropSpot`).
  Future<PlanProblem?> addItem(
    PlanItemKind pKind, {
    required int floor,
    int? x,
    int? y,
    String? room,
  }) {
    final vSpot = x != null && y != null
        ? (x: x, y: y)
        : itemDropSpot(_plan, floor, pKind, room: room);
    if (vSpot == null) {
      return Future.value(PlanProblem.outsideRoom);
    }

    return _apply(addItemTo(_plan, pKind, floor: floor, x: vSpot.x, y: vSpot.y));
  }

  Future<PlanProblem?> duplicateItem(int pId) => _apply(duplicateItemIn(_plan, pId));

  Future<PlanProblem?> moveItem(int pId, int pX, int pY) => _apply(moveItemIn(_plan, pId, pX, pY));

  Future<void> rotateItem(int pId) async {
    _plan = rotateItemIn(_plan, pId);
    await _store.save(_plan);
    notifyListeners();
  }

  Future<PlanProblem?> resizeItem(int pId, int pWidth, int pDepth) =>
      _apply(resizeItemIn(_plan, pId, pWidth, pDepth));

  Future<void> relabelItem(int pId, String pLabel) async {
    _plan = relabelItemIn(_plan, pId, pLabel);
    await _store.save(_plan);
    notifyListeners();
  }

  Future<void> removeItem(int pId) async {
    _plan = removeItemFrom(_plan, pId);
    await _store.save(_plan);
    notifyListeners();
  }

  Future<void> saveScene(String pRoom, PlanScene pScene) async {
    _plan = saveSceneIn(_plan, pRoom, pScene);
    await _store.save(_plan);
    notifyListeners();
  }

  /// Pose le plafond d'une pièce (plat ou en rampant), ou le retire avec null.
  Future<void> setCeiling(String pRoom, RoomCeiling? pCeiling) async {
    _plan = setCeilingIn(_plan, pRoom, pCeiling);
    await _store.save(_plan);
    notifyListeners();
  }

  Future<void> removeScene(String pRoom, String pName) async {
    _plan = removeSceneFrom(_plan, pRoom, pName);
    await _store.save(_plan);
    notifyListeners();
  }

  /// Repart des pièces saisies, en effaçant le plan dessiné.
  Future<void> resetFrom(House pHouse) async {
    _plan = planFromHouse(pHouse).copyWith(backdrop: _plan.backdrop);
    await _store.save(_plan);
    notifyListeners();
  }
}
