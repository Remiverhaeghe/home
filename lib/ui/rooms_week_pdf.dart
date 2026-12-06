import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/pdf_report.dart';
import '../logic/weekly_report.dart';
import '../state/house_controller.dart';
import '../state/notes_controller.dart';
import '../state/sensors_controller.dart';
import 'units_scope.dart';

/// Rapport de la semaine dernière en PDF : du lundi au dimanche, avec l'écart de chaque pièce sur
/// la semaine d'avant. Le fichier est proposé à l'enregistrement.
Future<void> exportWeekPdf(
  BuildContext pContext, {
  required SensorsController pSensors,
  required HouseController pHouse,
  required Future<bool> Function(String pFileName, Uint8List pBytes) pSaveFile,
  NotesController? pNotes,
  DateTime Function() pClock = DateTime.now,
}) async {
  final vTexts = AppLocalizations.of(pContext);
  final vMessenger = ScaffoldMessenger.of(pContext);
  final vNow = pClock();
  final vStart = lastFullWeekStart(vNow);
  final vReport = buildWeeklyReport(
    pSensors.sensors,
    pHouse.house,
    vStart,
    pNotes?.notes ?? const [],
  );
  final vName =
      'home-rapport-semaine-${vStart.year}-${vStart.month.toString().padLeft(2, '0')}-'
      '${vStart.day.toString().padLeft(2, '0')}.pdf';
  if (await pSaveFile(
    vName,
    buildWeeklyReportPdf(vReport, vNow, pUnits: UnitsScope.of(pContext)),
  )) {
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.roomsWeekPdfSaved)));
  }
}
