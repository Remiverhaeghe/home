import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../background/alert_notifier.dart';
import '../l10n/gen/app_localizations.dart';
import '../state/ac_controller.dart';
import '../state/house_controller.dart';
import '../state/onecta_controller.dart';
import '../state/pellet_controller.dart';
import '../state/plan_controller.dart';
import '../state/relay_controller.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';
import 'ac_screen.dart';
import 'onecta_screen.dart';
import 'pellet_screen.dart';
import 'plan_screen.dart';

/// Onglet Chauffage : un point d'entrée vers les climatisations, le poêle et le pilotage, qui
/// s'ouvrent comme depuis le menu « Plus » des capteurs. Une entrée sans son contrôleur n'est pas
/// montrée.
class HeatingScreen extends StatelessWidget {
  const HeatingScreen({
    super.key,
    required this.sensors,
    required this.saveFile,
    this.ac,
    this.pellet,
    this.onecta,
    this.plan,
    this.relays,
    this.house,
    this.notifier,
    this.files,
  });

  final SensorsController sensors;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;
  final AcController? ac;
  final PelletController? pellet;
  final OnectaController? onecta;
  final PlanController? plan;
  final RelayController? relays;
  final HouseController? house;
  final AlertNotifier? notifier;
  final BackgroundFiles? files;

  void _open(BuildContext pContext, WidgetBuilder pBuilder) =>
      Navigator.of(pContext).push(MaterialPageRoute<void>(builder: pBuilder));

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.heatingTitle)),
      body: ListView(
        children: [
          if (ac != null)
            ListTile(
              key: const Key('heating-ac'),
              leading: const Icon(Icons.ac_unit),
              title: Text(vTexts.acOpen),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(pContext, (_) => AcScreen(controller: ac!, sensors: sensors)),
            ),
          if (pellet != null)
            ListTile(
              key: const Key('heating-pellet'),
              leading: const Icon(Icons.local_fire_department_outlined),
              title: Text(vTexts.pelletOpen),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(pContext, (_) => PelletScreen(controller: pellet!)),
            ),
          if (onecta != null)
            ListTile(
              key: const Key('heating-onecta'),
              leading: const Icon(Icons.cloud_outlined),
              title: Text(vTexts.onectaOpen),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(pContext, (_) => OnectaScreen(controller: onecta!)),
            ),
          if (ac != null && plan != null)
            ListTile(
              key: const Key('heating-plan'),
              leading: const Icon(Icons.tune),
              title: Text(vTexts.planOpen),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(
                pContext,
                (_) => PlanScreen(
                  plan: plan!,
                  ac: ac!,
                  sensors: sensors,
                  pellet: pellet,
                  files: files,
                  relays: relays,
                  house: house,
                  notifier: notifier,
                  saveFile: saveFile,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
