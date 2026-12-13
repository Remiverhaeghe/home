import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../background/background_control.dart';
import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/ac_units.dart';
import '../logic/climate_exchange.dart';
import '../logic/host_mask.dart';
import '../logic/onecta.dart';
import '../logic/pellet.dart';
import '../logic/probes.dart';
import '../state/ac_controller.dart';
import '../state/drying_controller.dart';
import '../state/house_controller.dart';
import '../state/notes_controller.dart';
import '../state/pellet_controller.dart';
import '../state/sensors_controller.dart';
import '../state/weather_controller.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import 'logs_screen.dart';
import 'house_timeline_screen.dart';
import 'reading_health_screen.dart';
import 'rooms_screen.dart';
import 'sensor_care_screen.dart';
import 'sensors_screen.dart';
import 'tabbed_screen.dart';

/// Entretien des capteurs ; avec le journal de fichiers, l'état des relevés vient en second onglet.
Widget careMenuScreen({
  required AppLocalizations texts,
  required SensorsController sensors,
  required FileSaver saveFile,
  HouseController? house,
  WeatherController? weather,
  BackgroundFiles? files,
  BackgroundControl? background,
  Tp357Link? link,
  DetailLog? detail,
}) {
  final vCare = SensorCareScreen(
    controller: sensors,
    saveFile: saveFile,
    house: house,
    weather: weather,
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
          house: house?.house,
          controller: sensors,
          detail: detail,
          embedded: true,
        ),
      ),
    ],
  );
}

/// Noms que l'historique des commandes donne aux adresses masquées des clims et du poêle.
Map<String, String> deviceNames(AcController? pAc, PelletController? pPellet) => {
  for (final vUnit in pAc?.units ?? const <AcUnit>[]) maskHost(vUnit.host): vUnit.name,
  if (pPellet?.stove case final PelletStove vStove) maskHost(vStove.host): vStove.name,
};

/// Chronologie de la maison.
Widget timelineMenuScreen({
  required BackgroundFiles files,
  DetailLog? detail,
  NotesController? notes,
  DryingController? drying,
  AcController? ac,
  PelletController? pellet,
}) => HouseTimelineScreen(
  files: files,
  detail: detail,
  notes: notes,
  drying: drying,
  names: deviceNames(ac, pellet),
);

/// Les journaux de l'écran des capteurs, avec les sources qu'il a reçues.
Widget logsMenuScreen(SensorsScreen pScreen) => LogsScreen(
  log: pScreen.errorLog!,
  saveFile: pScreen.saveFile,
  settingsJournal: pScreen.settingsJournal,
  detail: pScreen.detailLog,
  commandLog: pScreen.commandLog,
  files: pScreen.files,
  probes: pScreen.probeStore,
  names: deviceNames(pScreen.acController, pScreen.pelletController),
);

/// Les pièces, ouvertes depuis le menu, avec tout ce que l'écran des capteurs a reçu.
Widget roomsMenuScreen(SensorsScreen pScreen) => RoomsScreen(
  sensors: pScreen.controller,
  house: pScreen.houseController!,
  weather: pScreen.weatherController,
  saveFile: pScreen.saveFile,
  probeStore: pScreen.probeStore,
  notes: pScreen.notes,
  drying: pScreen.drying,
  budget: pScreen.budget,
  pinRoom: pScreen.pinRoom,
  pickFile: pScreen.pickFile,
  files: pScreen.files,
  ac: pScreen.acController,
  pellet: pScreen.pelletController,
  probeNames: {
    for (final vUnit in pScreen.acController?.units ?? const <AcUnit>[])
      acProbeId(vUnit.host): vUnit.name,
    for (final vClim in pScreen.onectaController?.clims ?? const <OnectaClim>[])
      onectaProbeId(vClim.key): vClim.name,
    if (pScreen.pelletController?.stove != null)
      stoveProbeId: pScreen.pelletController!.stove!.name,
  },
);

/// Enregistre tous les capteurs dans un fichier d'échange que l'on ouvre ensuite dans Atelier.
Future<void> exportForAtelier(BuildContext pContext, SensorsScreen pScreen) async {
  final vTexts = AppLocalizations.of(pContext);
  final vBytes = Uint8List.fromList(utf8.encode(exchangeJson(pScreen.controller.sensors)));
  final vSaved = await pScreen.saveFile('home-climat.json', vBytes);
  if (vSaved && pContext.mounted) {
    ScaffoldMessenger.of(pContext).showSnackBar(SnackBar(content: Text(vTexts.exportDone)));
  }
}
