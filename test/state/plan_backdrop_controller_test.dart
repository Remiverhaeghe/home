import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/storage/house_plan_store.dart';

void main() {
  const vHouse = House(places: {'a': SensorPlace(room: 'Salon', floor: 0, area: 20)});
  final vBytes = Uint8List.fromList([1, 2, 3]);

  test('poser, régler puis retirer l\'image garde plan et fichier d\'accord', () async {
    final vStore = MemoryHousePlanStore();
    final vController = HousePlanController(vStore);
    await vController.load(seed: vHouse);

    await vController.setBackdrop(vBytes, 0.5, floor: 0);
    expect(vController.backdropImage, vBytes);
    expect(vStore.backdrop, vBytes);

    await vController.moveBackdrop(300, 0);
    await vController.setBackdropOpacity(0.9);
    expect(await vController.resizeBackdrop(12000), isNull);
    expect(vStore.saved!.backdrop!.width, 12000);
    expect(vStore.saved!.backdrop!.opacity, 0.9);

    await vController.clearBackdrop();
    expect(vController.backdropImage, isNull);
    expect(vStore.backdrop, isNull);
    expect(vStore.saved!.backdrop, isNull);
  });

  test('l\'image revient au rechargement, et survit à « repartir des pièces »', () async {
    final vStore = MemoryHousePlanStore();
    final vFirst = HousePlanController(vStore);
    await vFirst.load(seed: vHouse);
    await vFirst.setBackdrop(vBytes, 1, floor: 0);

    final vSecond = HousePlanController(vStore);
    await vSecond.load(seed: vHouse);
    expect(vSecond.backdropImage, vBytes);

    await vSecond.resetFrom(vHouse);
    expect(vSecond.plan.backdrop, isNotNull);
  });
}
