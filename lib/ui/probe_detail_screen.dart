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
class ProbeDetailScreen extends StatefulWidget {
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
  State<ProbeDetailScreen> createState() => _ProbeDetailScreenState();
}

/// Périodes de la courbe, en jours avant le dernier relevé ; null pour tout.
const _periods = <int?>[1, 7, 30, null];

class _ProbeDetailScreenState extends State<ProbeDetailScreen> {
  int? _days = 7;

  String get name => widget.name;
  List<ProbeReading> get readings => widget.readings;
  List<({DateTime at, double temp})> get overlay => widget.overlay;
  String? get overlayName => widget.overlayName;
  Future<bool> Function(String pFileName, Uint8List pBytes)? get saveFile => widget.saveFile;
  VoidCallback? get onEditPlace => widget.onEditPlace;

  /// Relevés de la période choisie.
  List<ProbeReading> _shown() {
    if (_days == null || readings.isEmpty) {
      return readings;
    }
    final vFrom = readings.last.at.subtract(Duration(days: _days!));

    return [
      for (final vReading in readings)
        if (vReading.at.isAfter(vFrom)) vReading,
    ];
  }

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
          SegmentedButton<int?>(
            key: const Key('probe-period'),
            showSelectedIcon: false,
            segments: [
              for (final vPeriod in _periods)
                ButtonSegment(
                  value: vPeriod,
                  label: Text(switch (vPeriod) {
                    1 => vTexts.periodDay,
                    7 => vTexts.periodWeek,
                    30 => vTexts.periodMonth,
                    _ => vTexts.periodAll,
                  }),
                ),
            ],
            selected: {_days},
            onSelectionChanged: (pChoice) => setState(() => _days = pChoice.first),
          ),
          const SizedBox(height: 12),
          ProbeChart(
            probe: [for (final vR in _shown()) (at: vR.at, temp: vR.temp)],
            overlay: _days == null || readings.isEmpty
                ? overlay
                : [
                    for (final vR in overlay)
                      if (vR.at.isAfter(readings.last.at.subtract(Duration(days: _days!)))) vR,
                  ],
          ),
          if (overlayName != null && overlay.isNotEmpty)
            Text(vTexts.probeOverlay(overlayName!), key: const Key('probe-overlay')),
        ],
      ),
    );
  }
}
