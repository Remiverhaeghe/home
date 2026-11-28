import 'package:home/logic/demo.dart' as lib;
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';

/// Même maison fictive que dans l'appli, à une date fixe pour que les captures restent stables.
List<Sensor> demoSensors() => lib.demoSensors(DateTime(2026, 11, 26));

House demoHouse() => lib.demoHouse();
