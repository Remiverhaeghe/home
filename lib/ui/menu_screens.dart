import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../background/background_control.dart';
import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/ac_units.dart';
import '../logic/climate_exchange.dart';
import '../logic/host_mask.dart';
import '../logic/pellet.dart';
import '../state/ac_controller.dart';
import '../state/command_log.dart';
import '../state/drying_controller.dart';
import '../state/house_controller.dart';
import '../state/notes_controller.dart';
import '../state/pellet_controller.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import 'command_history_screen.dart';
import 'file_pickers.dart';
import 'house_timeline_screen.dart';
import 'reading_health_screen.dart';
import 'sensor_care_screen.dart';
import 'sensors_screen.dart';
import 'tabbed_screen.dart';

/// Entretien des capteurs ; avec le journal de fichiers, l'état des relevés vient en second onglet.
Widget careMenuScreen({
  required AppLocalizations texts,
  required SensorsController sensors,
  required FileSaver saveFile,
  HouseController? house,
  BackgroundFiles? files,
  BackgroundControl? background,
  Tp357Link? link,
  DetailLog? detail,
}) {
  final vCare = SensorCareScreen(
    controller: sensors,
    saveFile: saveFile,
    house: house,
    embedded: files != null,
  );
  if (files == null) {
    return vCare;
  }

  return TabbedScreen(
    title: texts.careOpen,
    tabs: [
      (texts.tabCare, vCare),
      (
        texts.readingHealthOpen,
        ReadingHealthScreen(
          files: files,
          background: background,
          link: link ?? BleTp357Link(),
          sensors: sensors.sensors,
          detail: detail,
          embedded: true,
        ),
      ),
    ],
  );
}

/// Chronologie de la maison et historique des commandes, en deux onglets quand les deux existent.
Widget timelineMenuScreen({
  required AppLocalizations texts,
  BackgroundFiles? files,
  CommandLog? commandLog,
  DetailLog? detail,
  NotesController? notes,
  DryingController? drying,
  AcController? ac,
  PelletController? pellet,
}) {
  final vNames = {
    for (final vUnit in ac?.units ?? const <AcUnit>[]) maskHost(vUnit.host): vUnit.name,
    if (pellet?.stove case final PelletStove vStove) maskHost(vStove.host): vStove.name,
  };
  final vTimeline = files == null
      ? null
      : HouseTimelineScreen(
          files: files,
          detail: detail,
          notes: notes,
          drying: drying,
          names: vNames,
          embedded: commandLog != null,
        );
  final vCommands = commandLog == null
      ? null
      : CommandHistoryScreen(log: commandLog, names: vNames, embedded: vTimeline != null);
  if (vTimeline == null || vCommands == null) {
    return vTimeline ?? vCommands!;
  }

  return TabbedScreen(
    title: texts.timelineOpen,
    tabs: [(texts.tabTimeline, vTimeline), (texts.tabCommands, vCommands)],
  );
}

/// Enregistre tous les capteurs dans un fichier d'échange que l'on ouvre ensuite dans Atelier.
Future<void> exportForAtelier(BuildContext pContext, SensorsScreen pScreen) async {
  final vTexts = AppLocalizations.of(pContext);
  final vBytes = Uint8List.fromList(utf8.encode(exchangeJson(pScreen.controller.sensors)));
  final vSaved = await pScreen.saveFile('home-climat.json', vBytes);
  if (vSaved && pContext.mounted) {
    ScaffoldMessenger.of(pContext).showSnackBar(SnackBar(content: Text(vTexts.exportDone)));
  }
}
