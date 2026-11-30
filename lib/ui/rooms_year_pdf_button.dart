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

/// Bouton du bilan de l'année en PDF : on choisit l'année (celle en cours et les trois d'avant),
/// puis le fichier est proposé à l'enregistrement.
class RoomsYearPdfButton extends StatelessWidget {
  const RoomsYearPdfButton({
    super.key,
    required this.sensors,
    required this.house,
    required this.saveFile,
    this.notes,
    this.budget,
    this.ac,
    this.pellet,
    this.clock = DateTime.now,
  });

  final SensorsController sensors;
  final HouseController house;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;
  final NotesController? notes;
  final SiteBudgetController? budget;
  final AcController? ac;
  final PelletController? pellet;
  final DateTime Function() clock;

  Future<void> _export(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vNow = clock();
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
    final vHeating = ac == null
        ? null
        : yearHeating(
            pAc: ac!.runs,
            pHosts: [for (final vUnit in ac!.units) vUnit.host],
            pPellet: pellet?.stove == null ? null : pellet!.runs,
            pYear: vYear,
            pNow: vNow,
          );
    final vReport = buildAnnualReport(
      sensors.sensors,
      house.house,
      vYear,
      notes?.notes ?? const [],
      pExpenses: budget?.items ?? const [],
      pHeating: vHeating,
    );
    if (await saveFile('home-bilan-$vYear.pdf', buildAnnualReportPdf(vReport, vNow))) {
      vMessenger.hideCurrentSnackBar();
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.roomsYearPdfSaved)));
    }
  }

  @override
  Widget build(BuildContext pContext) => IconButton(
    key: const Key('rooms-year-pdf'),
    tooltip: AppLocalizations.of(pContext).roomsYearPdfOpen,
    icon: const Icon(Icons.calendar_view_month_outlined),
    onPressed: () => _export(pContext),
  );
}
