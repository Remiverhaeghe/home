/// Démo web de Home : la maison fictive de `logic/demo.dart`, en mémoire, sans capteur ni fichier.
///
/// Rien n'est lu ni écrit : pas de Bluetooth, pas de service d'arrière-plan, pas de réseau. Les
/// relevés sont ceux de trois jours fictifs finissant maintenant ; on peut ouvrir tous les écrans
/// de lecture. À compiler avec `flutter build web -t lib/main_web.dart`.
library;

import 'package:flutter/material.dart';

import 'app.dart';
import 'logic/demo.dart';
import 'state/house_controller.dart';
import 'state/house_plan_controller.dart';
import 'state/sensors_controller.dart';
import 'storage/house_plan_store.dart';
import 'storage/house_store.dart';
import 'storage/sensor_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final vNow = DateTime.now();
  // Trois jours de relevés qui finissent à l'heure d'ouverture de la page.
  final vSensors = SensorsController(
    MemorySensorStore(demoSensors(vNow.subtract(const Duration(days: 3)))),
  );
  await vSensors.load();
  final vHouse = HouseController(MemoryHouseStore(demoHouse()));
  await vHouse.load();
  final vPlan = HousePlanController(MemoryHousePlanStore());
  await vPlan.load(seed: vHouse.house);

  runApp(
    HomeApp(startTab: 0, controller: vSensors, houseController: vHouse, housePlan: vPlan),
  );
}
