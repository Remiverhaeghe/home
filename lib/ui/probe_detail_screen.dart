import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/probes.dart';
import '../logic/readings_csv.dart';
import 'csv_export_button.dart';
import 'probe_chart.dart';
import 'units_scope.dart';

/// Fiche d'une sonde (poêle ou clim) : sa courbe, celle d'un capteur de la même pièce pour
/// comparer, l'humidité quand l'appareil la donne, l'export CSV et l'emplacement.
class ProbeDetailScreen extends StatelessWidget {
  const ProbeDetailScreen({
    super.key,
    required this.name,
    required this.readings,
    this.overlay = const [],
    this.overlayName,
    this.saveFile,
    this.onEditPlace,
  });

  final String name;
  final List<ProbeReading> readings;

  /// Relevés d'un capteur de la même pièce et son nom, pour la superposition.
  final List<({DateTime at, double temp})> overlay;
  final String? overlayName;
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;
  final VoidCallback? onEditPlace;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vLast = readings.isEmpty ? null : readings.last;
    final vHumidity = vLast?.humidity;

    return Scaffold(
      appBar: AppBar(
        title: Text(vTexts.probeDetailTitle(name)),
        actions: [
          if (saveFile != null)
            CsvExportButton(
              name: name,
              saveFile: saveFile!,
              csv: (pDays) => probeReadingsCsv(readings, pDays: pDays),
            ),
          if (onEditPlace != null)
            IconButton(
              key: const Key('probe-edit-place'),
              tooltip: vTexts.placeEdit,
              icon: const Icon(Icons.place_outlined),
              onPressed: onEditPlace,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(vTexts.detailReadings(readings.length), style: vTheme.bodySmall),
          if (vLast != null) ...[
            const SizedBox(height: 8),
            Text(vUnits.temp(vLast.temp), style: vTheme.headlineMedium),
            if (vHumidity != null)
              Text(vTexts.probeHumidity(vHumidity.round()), key: const Key('probe-humidity')),
          ],
          const SizedBox(height: 16),
          ProbeChart(
            probe: [for (final vR in readings) (at: vR.at, temp: vR.temp)],
            overlay: overlay,
          ),
          if (overlayName != null && overlay.isNotEmpty)
            Text(vTexts.probeOverlay(overlayName!), key: const Key('probe-overlay')),
        ],
      ),
    );
  }
}
