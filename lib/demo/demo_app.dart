/// Application de démonstration : la maison fictive de `logic/demo.dart`, tout en mémoire.
///
/// Séparée de `main_web.dart` pour qu'un test la monte comme le navigateur le fera : rien n'y
/// lit ni n'écrit de fichier, aucun Bluetooth, aucun service d'arrière-plan, aucun réseau.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../logic/demo.dart';
import '../state/house_controller.dart';
import '../state/house_plan_controller.dart';
import '../state/sensors_controller.dart';
import '../storage/house_plan_store.dart';
import '../storage/house_store.dart';
import '../storage/sensor_store.dart';

/// Construit l'appli de démonstration : trois jours de relevés fictifs qui finissent à [pNow].
Future<Widget> buildDemoApp(DateTime pNow) async {
  final vSensors = SensorsController(
    MemorySensorStore(demoSensors(pNow.subtract(const Duration(days: 3)))),
  );
  await vSensors.load();
  final vHouse = HouseController(MemoryHouseStore(demoHouse()));
  await vHouse.load();
  final vPlan = HousePlanController(MemoryHousePlanStore());
  await vPlan.load(seed: vHouse.house);

  return HomeApp(
    demo: true,
    startTab: 0,
    controller: vSensors,
    houseController: vHouse,
    housePlan: vPlan,
  );
}
