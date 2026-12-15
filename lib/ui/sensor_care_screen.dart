import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/calibration.dart';
import '../logic/climate_exchange.dart';
import '../logic/house.dart';
import '../logic/reading.dart';
import '../logic/silent_sensors.dart';
import '../state/house_controller.dart';
import '../state/sensors_controller.dart';
import '../state/weather_controller.dart';
import 'action_label.dart';
import 'curve_analysis_section.dart';
import 'dashboard_title.dart';
import 'moved_sensors_section.dart';
import 'old_readings_section.dart';
import 'open_windows_section.dart';
import 'readings_check_section.dart';
import 'reference_calibration_section.dart';
import 'units_scope.dart';
import 'screen_frame.dart';

/// Entretien des capteurs : ceux muets depuis des jours, à archiver, et l'étalonnage de deux
/// capteurs posés côte à côte.
class SensorCareScreen extends StatefulWidget {
  const SensorCareScreen({
    super.key,
    this.embedded = false,
    required this.controller,
    required this.saveFile,
    this.house,
    this.weather,
    this.clock = DateTime.now,
  });

  final SensorsController controller;

  /// Enregistre un fichier ; renvoie false s'il n'a pas été enregistré.
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;

  /// Maison, où se range le décalage d'un capteur ; sans elle, l'étalonnage conseille sans appliquer.
  final HouseController? house;

  /// Météo archivée : donne la température extérieure aux analyses de courbes.
  final WeatherController? weather;
  final DateTime Function() clock;

  /// Vrai quand l'écran est un onglet d'un écran hôte : sans barre à lui.
  final bool embedded;

  @override
  State<SensorCareScreen> createState() => _SensorCareScreenState();
}

class _SensorCareScreenState extends State<SensorCareScreen> {
  String? _reference;
  String? _target;

  Future<void> _archive(Sensor pSensor) async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vConfirmed = await showDialog<bool>(
      context: context,
      builder: (pContext) => AlertDialog(
        title: Text(vTexts.careArchiveTitle(pSensor.title)),
        content: Text(vTexts.careArchiveBody),
        actions: [
          TextButton(
            key: const Key('archive-cancel'),
            onPressed: () => Navigator.pop(pContext, false),
            child: ActionLabel(Icons.close, vTexts.cancel),
          ),
          FilledButton(
            key: const Key('archive-confirm'),
            onPressed: () => Navigator.pop(pContext, true),
            child: ActionLabel(Icons.archive_outlined, vTexts.careArchive),
          ),
        ],
      ),
    );
    if (vConfirmed != true) {
      return;
    }
    final vSaved = await widget.saveFile(
      archiveFileName(pSensor.name),
      Uint8List.fromList(utf8.encode(exchangeJson([pSensor]))),
    );
    if (!vSaved) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.careArchiveFailed)));

      return;
    }
    await widget.controller.removeSensor(pSensor.name);
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.careArchiveDone(pSensor.title))));
  }

  Future<void> _apply(String pTargetName, double pOffset) async {
    final vHouse = widget.house;
    if (vHouse == null) {
      return;
    }
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vUnits = UnitsScope.of(context);
    await vHouse.setPlace(pTargetName, vHouse.house.placeOf(pTargetName).withOffset(pOffset));
    vMessenger.showSnackBar(
      SnackBar(content: Text(vTexts.careCalibApplied(vUnits.delta(pOffset)))),
    );
  }

  Sensor? _find(List<Sensor> pSensors, String? pName) =>
      pSensors.where((pSensor) => pSensor.name == pName).firstOrNull;

  Widget _picker(
    String pLabel,
    List<Sensor> pSensors,
    Sensor? pValue,
    ValueChanged<String?> pChanged,
    Key pKey,
  ) => Row(
    children: [
      SizedBox(width: 96, child: Text(pLabel)),
      Expanded(
        child: DropdownButton<String>(
          key: pKey,
          isExpanded: true,
          value: pValue?.name,
          items: [
            for (final vSensor in pSensors)
              DropdownMenuItem(value: vSensor.name, child: Text(vSensor.title)),
          ],
          onChanged: pChanged,
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;

    return screenFrame(
      embedded: widget.embedded,
      appBar: AppBar(title: Text(vTexts.careTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([widget.controller, if (widget.house != null) widget.house!]),
        builder: (pContext, _) {
          final vSensors = widget.controller.sensors;
          final vSilent = silentSensors(vSensors, widget.clock());
          final vA = _find(vSensors, _reference) ?? (vSensors.isNotEmpty ? vSensors.first : null);
          final vB = _find(vSensors, _target) ?? (vSensors.length > 1 ? vSensors[1] : null);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DashboardTitle(icon: Icons.sensors_off, text: vTexts.careSilentTitle),
              const SizedBox(height: 8),
              if (vSilent.isEmpty)
                Text(vTexts.careSilentNone, key: const Key('care-silent-none'))
              else
                for (final vItem in vSilent)
                  ListTile(
                    key: Key('care-silent-${vItem.sensor.name}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(vTexts.careSilentLine(vItem.sensor.title, vItem.silentFor.inDays)),
                    trailing: OutlinedButton(
                      key: Key('care-archive-${vItem.sensor.name}'),
                      onPressed: () => _archive(vItem.sensor),
                      child: ActionLabel(Icons.archive_outlined, vTexts.careArchive),
                    ),
                  ),
              const SizedBox(height: 24),
              MovedSensorsSection(sensors: vSensors, now: widget.clock()),
              const SizedBox(height: 24),
              OpenWindowsSection(sensors: vSensors, now: widget.clock()),
              const SizedBox(height: 24),
              CurveAnalysisSection(
                sensors: vSensors,
                now: widget.clock(),
                outdoor: widget.weather?.readings ?? const [],
              ),
              const SizedBox(height: 24),
              OldReadingsSection(
                controller: widget.controller,
                saveFile: widget.saveFile,
                now: widget.clock(),
              ),
              const SizedBox(height: 24),
              ReadingsCheckSection(controller: widget.controller, clock: widget.clock),
              const SizedBox(height: 24),
              DashboardTitle(icon: Icons.compare, text: vTexts.careCalibTitle),
              const SizedBox(height: 8),
              Text(vTexts.careCalibHint),
              const SizedBox(height: 8),
              if (vSensors.length < 2 || vA == null || vB == null)
                Text(vTexts.careCalibNeedTwo, key: const Key('care-calib-need-two'))
              else ...[
                _picker(
                  vTexts.careCalibRef,
                  vSensors,
                  vA,
                  (pName) => setState(() => _reference = pName),
                  const Key('care-reference'),
                ),
                _picker(
                  vTexts.careCalibTarget,
                  vSensors,
                  vB,
                  (pName) => setState(() => _target = pName),
                  const Key('care-target'),
                ),
                const SizedBox(height: 8),
                _calibration(pContext, vA, vB),
              ],
              if (widget.house != null) ...[
                const SizedBox(height: 24),
                ReferenceCalibrationSection(sensors: vSensors, house: widget.house!),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _calibration(BuildContext pContext, Sensor pA, Sensor pB) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    if (pA.name == pB.name) {
      return Text(vTexts.careCalibNeedTwo, key: const Key('care-calib-need-two'));
    }
    final vAdvice = calibrationAdvice(
      pA.readings,
      pB.readings,
      pReferenceOffset: widget.house?.house.placeOf(pA.name).offset ?? 0,
    );
    if (vAdvice == null) {
      return Text(
        vTexts.careCalibNotEnough(calibrationMinPairs),
        key: const Key('care-calib-not-enough'),
      );
    }
    if (!vAdvice.reliable) {
      return Text(
        vTexts.careCalibUnstable(vUnits.delta(vAdvice.spread).replaceFirst('+', '')),
        key: const Key('care-calib-unstable'),
      );
    }
    if (!vAdvice.needed) {
      return Text(
        vTexts.careCalibSame(vUnits.delta(vAdvice.medianGap), vAdvice.pairs),
        key: const Key('care-calib-same'),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          vTexts.careCalibAdvice(
            vUnits.delta(vAdvice.medianGap),
            vAdvice.pairs,
            vUnits.delta(vAdvice.offsetForB),
          ),
          key: const Key('care-calib-advice'),
        ),
        if (widget.house != null && vAdvice.offsetForB.abs() <= offsetMax)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonal(
              key: const Key('care-calib-apply'),
              onPressed: () => _apply(pB.name, vAdvice.offsetForB),
              child: ActionLabel(Icons.check, vTexts.careCalibApply),
            ),
          ),
      ],
    );
  }
}
