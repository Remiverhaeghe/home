import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/pdf_report.dart';
import '../logic/weekly_report.dart';
import '../state/house_controller.dart';
import '../state/notes_controller.dart';
import '../state/sensors_controller.dart';

/// Bouton du rapport de la semaine dernière en PDF : du lundi au dimanche, avec l'écart de chaque
/// pièce sur la semaine d'avant. Le fichier est proposé à l'enregistrement.
class RoomsWeekPdfButton extends StatelessWidget {
  const RoomsWeekPdfButton({
    super.key,
    required this.sensors,
    required this.house,
    required this.saveFile,
    this.notes,
    this.clock = DateTime.now,
  });

  final SensorsController sensors;
  final HouseController house;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;
  final NotesController? notes;
  final DateTime Function() clock;

  Future<void> _export(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vNow = clock();
    final vStart = lastFullWeekStart(vNow);
    final vReport = buildWeeklyReport(
      sensors.sensors,
      house.house,
      vStart,
      notes?.notes ?? const [],
    );
    final vName =
        'home-rapport-semaine-${vStart.year}-${vStart.month.toString().padLeft(2, '0')}-'
        '${vStart.day.toString().padLeft(2, '0')}.pdf';
    if (await saveFile(vName, buildWeeklyReportPdf(vReport, vNow))) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.roomsWeekPdfSaved)));
    }
  }

  @override
  Widget build(BuildContext pContext) => IconButton(
    key: const Key('rooms-week-pdf'),
    tooltip: AppLocalizations.of(pContext).roomsWeekPdfOpen,
    icon: const Icon(Icons.date_range_outlined),
    onPressed: () => _export(pContext),
  );
}
