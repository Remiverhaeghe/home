import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/readings_csv.dart';
import '../logic/reading.dart';

/// Bouton d'export CSV d'un capteur : on choisit la période, le fichier est enregistré par
/// [saveFile] sous le nom du capteur.
class CsvExportButton extends StatelessWidget {
  const CsvExportButton({
    super.key,
    required this.name,
    this.readings = const [],
    required this.saveFile,
    this.csv,
  });

  final String name;
  final List<Reading> readings;

  /// Construit le texte du fichier pour une période (null : tout) ; par défaut, celui des relevés
  /// d'un capteur. Les sondes fournissent le leur et activent le bouton avec [csv].
  final String Function(int? pDays)? csv;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;

  Future<void> _export(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vChoice = await showDialog<({int? days})>(
      context: pContext,
      builder: (pDialog) => SimpleDialog(
        title: Text(vTexts.exportCsvTitle),
        children: [
          for (final vDays in csvPeriods)
            SimpleDialogOption(
              key: Key('csv-${vDays ?? 'all'}'),
              onPressed: () => Navigator.pop(pDialog, (days: vDays)),
              child: Text(switch (vDays) {
                7 => vTexts.exportCsvWeek,
                30 => vTexts.exportCsvMonth,
                365 => vTexts.exportCsvYear,
                _ => vTexts.exportCsvAll,
              }),
            ),
        ],
      ),
    );
    if (vChoice == null) {
      return;
    }
    final vText = csv != null ? csv!(vChoice.days) : readingsCsv(readings, pDays: vChoice.days);
    final vSafe = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-');
    if (await saveFile('home-$vSafe.csv', Uint8List.fromList(utf8.encode(vText)))) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.exportCsvSaved)));
    }
  }

  @override
  Widget build(BuildContext pContext) => IconButton(
    key: const Key('csv-export'),
    tooltip: AppLocalizations.of(pContext).exportCsvTitle,
    icon: const Icon(Icons.table_view_outlined),
    onPressed: readings.isEmpty && csv == null ? null : () => _export(pContext),
  );
}
