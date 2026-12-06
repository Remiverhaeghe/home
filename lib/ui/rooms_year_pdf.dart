import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/annual_report.dart';
import '../logic/pdf_report.dart';
import '../state/ac_controller.dart';
import '../state/house_controller.dart';
import '../state/notes_controller.dart';
import '../state/pellet_controller.dart';
import '../state/sensors_controller.dart';
import '../state/site_budget_controller.dart';
import 'units_scope.dart';

/// Bilan de l'année en PDF : on choisit l'année (celle en cours et les trois d'avant), puis le
/// fichier est proposé à l'enregistrement.
Future<void> exportYearPdf(
  BuildContext pContext, {
  required SensorsController pSensors,
  required HouseController pHouse,
  required Future<bool> Function(String pFileName, Uint8List pBytes) pSaveFile,
  NotesController? pNotes,
  SiteBudgetController? pBudget,
  AcController? pAc,
  PelletController? pPellet,
  DateTime Function() pClock = DateTime.now,
}) async {
  final vTexts = AppLocalizations.of(pContext);
  final vMessenger = ScaffoldMessenger.of(pContext);
  final vUnits = UnitsScope.of(pContext);
  final vNow = pClock();
  final vYear = await showDialog<int>(
    context: pContext,
    builder: (pDialog) => SimpleDialog(
      title: Text(vTexts.roomsYearChoose),
      children: [
        for (var vBack = 0; vBack <= 3; vBack++)
          SimpleDialogOption(
            key: Key('year-choice-$vBack'),
            onPressed: () => Navigator.pop(pDialog, vNow.year - vBack),
            child: Text('${vNow.year - vBack}'),
          ),
      ],
    ),
  );
  if (vYear == null) {
    return;
  }
  final vHeating = pAc == null
      ? null
      : yearHeating(
          pAc: pAc.runs,
          pHosts: [for (final vUnit in pAc.units) vUnit.host],
          pPellet: pPellet?.stove == null ? null : pPellet!.runs,
          pYear: vYear,
          pNow: vNow,
        );
  final vReport = buildAnnualReport(
    pSensors.sensors,
    pHouse.house,
    vYear,
    pNotes?.notes ?? const [],
    pExpenses: pBudget?.items ?? const [],
    pHeating: vHeating,
  );
  if (await pSaveFile(
    'home-bilan-$vYear.pdf',
    buildAnnualReportPdf(vReport, vNow, pUnits: vUnits),
  )) {
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.roomsYearPdfSaved)));
  }
}
