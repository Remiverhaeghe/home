/// Démo web de Home : la maison fictive de `logic/demo.dart`, en mémoire, sans capteur ni fichier.
///
/// À compiler avec `flutter build web -t lib/main_web.dart` ; voir `demo/demo_app.dart`.
library;

import 'package:flutter/material.dart';

import 'demo/demo_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(await buildDemoApp(DateTime.now()));
}
