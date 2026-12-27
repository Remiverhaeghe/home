import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/climate_stats.dart';
import '../logic/house.dart';
import '../logic/reading.dart';
import 'action_label.dart';
import 'air_metrics_section.dart';
import 'analysis_section.dart';
import '../state/notes_controller.dart';
import 'csv_export_button.dart';
import 'dashboard_title.dart';
import 'day_chart.dart';
import 'insights_section.dart';
import 'last_year_section.dart';
import 'notes_section.dart';
import 'period_compare_section.dart';
import 'readings_chart.dart';
import 'periods_section.dart';
import 'theme.dart';
import 'trends_section.dart';
import 'hour_grid_section.dart';
import 'typical_day_section.dart';
import 'units_scope.dart';
import 'why_cold_section.dart';

/// Détail d'un capteur : courbes des quatorze derniers jours, minimum et maximum.
class SensorDetailScreen extends StatefulWidget {
  const SensorDetailScreen({
    super.key,
    required this.sensor,
    this.onRename,
    this.onEditPlace,
    this.outdoor = const [],
    this.clim = const [],
    this.notes,
    this.others = const [],
    this.house = const House(),
    this.onSplit,
    this.saveFile,
    this.clock = DateTime.now,
  });

  final Sensor sensor;

  /// Range le nom donné au capteur ; sans lui, le nom ne se change pas ici.
  final Future<void> Function(String pLabel)? onRename;

  /// Ouvre la saisie de l'emplacement ; sans lui, le bouton n'apparaît pas.
  final Future<void> Function()? onEditPlace;

  /// Relevés extérieurs pour comparer ; vides sans météo.
  final List<Reading> outdoor;

  /// Relevés de la clim de la pièce, tracés en pointillés dans les trous du capteur.
  final List<Reading> clim;

  /// Notes datées ; sans lui, la section n'apparaît pas.
  final NotesController? notes;

  /// Les autres capteurs et la maison, pour l'effet d'une note dans les autres pièces.
  final List<Sensor> others;
  final House house;

  /// Déplace une période de mesure vers un autre capteur ; sans lui, la section n'apparaît pas.
  final Future<bool> Function(DateTime pFrom, DateTime pTo, String pName)? onSplit;

  /// Enregistre un fichier ; sans lui, pas d'export CSV.
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;

  /// Date du jour, pour la journée type et la comparaison avec l'an dernier.
  final DateTime Function() clock;

  /// Nombre de jours montrés sur les courbes.
  static const shownDays = 14;

  @override
  State<SensorDetailScreen> createState() => _SensorDetailScreenState();
}

class _SensorDetailScreenState extends State<SensorDetailScreen> {
  late var _title = widget.sensor.title;

  Sensor get sensor => widget.sensor;

  Future<void> _rename() async {
    final vLabel = await showDialog<String>(
      context: context,
      builder: (_) =>
          _RenameDialog(current: _title == sensor.name ? '' : _title, device: sensor.name),
    );
    if (vLabel == null) {
      return;
    }
    await widget.onRename?.call(vLabel);
    if (mounted) {
      setState(() => _title = vLabel.trim().isEmpty ? sensor.name : vLabel.trim());
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vColors = HomeColors.of(pContext);
    final vNumber = NumberFormat('0.0', Localizations.localeOf(pContext).toString());
    final vUnits = UnitsScope.of(pContext);
    final vAll = dailyAverages(sensor.readings);
    final vDays = vAll.length > SensorDetailScreen.shownDays
        ? vAll.sublist(vAll.length - SensorDetailScreen.shownDays)
        : vAll;
    final vTemps = vDays.map((pDay) => pDay.temp);
    final vHumidities = vDays.map((pDay) => pDay.humidity);

    return Scaffold(
      appBar: AppBar(
        title: Text(vTexts.detailTitle(_title)),
        actions: [
          if (widget.saveFile != null)
            CsvExportButton(
              name: sensor.name,
              readings: sensor.readings,
              saveFile: widget.saveFile!,
            ),
          if (widget.onEditPlace != null)
            IconButton(
              tooltip: vTexts.placeEdit,
              icon: const Icon(Icons.place_outlined),
              onPressed: widget.onEditPlace,
            ),
          if (widget.onRename != null)
            IconButton(
              tooltip: vTexts.detailRename,
              icon: const Icon(Icons.edit_outlined),
              onPressed: _rename,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
        children: [
          Text(vTexts.detailReadings(sensor.readings.length), style: vTheme.bodySmall),
          AnalysisSection(readings: sensor.readings, outdoor: widget.outdoor),
          if (widget.onSplit != null)
            PeriodsSection(
              sensor: sensor,
              onSplit: (pFrom, pTo, pName) async {
                final vDone = await widget.onSplit!(pFrom, pTo, pName);
                if (vDone && mounted) {
                  // La fiche montre l'ancien capteur : on revient à la liste, à jour
                  Navigator.pop(context);
                }

                return vDone;
              },
            ),
          if (widget.notes != null)
            NotesSection(
              controller: widget.notes!,
              sensor: sensor,
              others: widget.others,
              house: widget.house,
            ),
          const SizedBox(height: 12),
          DashboardTitle(icon: Icons.show_chart, text: vTexts.chartDetailTitle),
          const SizedBox(height: 8),
          ReadingsChart(readings: sensor.readings, outdoor: widget.outdoor, clim: widget.clim),
          const SizedBox(height: 16),
          DashboardTitle(icon: Icons.bar_chart, text: vTexts.detailChartTitle),
          const SizedBox(height: 8),
          if (vDays.length < 2)
            Text(vTexts.detailNotEnough)
          else ...[
            DayChart(days: vDays, semanticLabel: vTexts.detailChartLabel(vDays.length)),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vTexts.detailTemperature,
                        style: vTheme.titleSmall?.copyWith(color: vColors.temperature),
                      ),
                      Text(
                        vTexts.detailRange(
                          vTexts.temperatureValue(
                            vUnits.temp(vTemps.reduce((pA, pB) => pA < pB ? pA : pB)),
                          ),
                          vTexts.temperatureValue(
                            vUnits.temp(vTemps.reduce((pA, pB) => pA > pB ? pA : pB)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vTexts.detailHumidity,
                        style: vTheme.titleSmall?.copyWith(color: vColors.humidity),
                      ),
                      Text(
                        vTexts.detailRange(
                          vTexts.humidityValue(
                            vNumber.format(vHumidities.reduce((pA, pB) => pA < pB ? pA : pB)),
                          ),
                          vTexts.humidityValue(
                            vNumber.format(vHumidities.reduce((pA, pB) => pA > pB ? pA : pB)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          // Les analyses secondaires se déplient : l'écran garde l'essentiel à portée du pouce
          ExpansionTile(
            key: const Key('sensor-more'),
            tilePadding: EdgeInsets.zero,
            title: Text(vTexts.detailMore, style: vTheme.titleMedium),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WhyColdSection(
                sensor: sensor,
                others: widget.others,
                outdoor: widget.outdoor,
                now: widget.clock(),
              ),
              InsightsSection(readings: sensor.readings),
              AirMetricsSection(readings: sensor.readings, now: widget.clock()),
              TrendsSection(readings: sensor.readings, outdoor: widget.outdoor),
              TypicalDaySection(readings: sensor.readings, now: widget.clock()),
              HourGridSection(readings: sensor.readings, now: widget.clock()),
              LastYearSection(readings: sensor.readings, now: widget.clock()),
              PeriodCompareSection(readings: sensor.readings, now: widget.clock()),
            ],
          ),
        ],
      ),
    );
  }
}

/// Saisie du nom. Le champ vit dans cette boîte : il n'est détruit qu'avec elle.
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.current, required this.device});

  final String current;
  final String device;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _field = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.detailRename),
      content: TextField(
        controller: _field,
        autofocus: true,
        decoration: InputDecoration(
          hintText: vTexts.detailRenameHint,
          helperText: vTexts.detailRenameDevice(widget.device),
          helperMaxLines: 2,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(pContext, _field.text),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
