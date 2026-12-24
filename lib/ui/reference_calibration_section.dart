import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/air_metrics.dart';
import '../logic/house.dart';
import '../logic/reading.dart';
import '../state/house_controller.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';
import 'expandable_text.dart';

/// Étalonnage sur un thermomètre de référence : l'utilisateur donne ce que lit son thermomètre
/// posé à côté du capteur, et Home calcule le décalage à appliquer au capteur.
class ReferenceCalibrationSection extends StatefulWidget {
  const ReferenceCalibrationSection({super.key, required this.sensors, required this.house});

  final List<Sensor> sensors;
  final HouseController house;

  @override
  State<ReferenceCalibrationSection> createState() => _ReferenceCalibrationSectionState();
}

class _ReferenceCalibrationSectionState extends State<ReferenceCalibrationSection> {
  final _reference = TextEditingController();
  String? _sensorName;
  double? _offset;
  var _applied = false;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Sensor? get _sensor {
    final vWithReadings = [
      for (final vSensor in widget.sensors)
        if (vSensor.readings.isNotEmpty) vSensor,
    ];

    return vWithReadings.where((pSensor) => pSensor.name == _sensorName).firstOrNull ??
        vWithReadings.firstOrNull;
  }

  void _compute() {
    final vSensor = _sensor;
    final vValue = double.tryParse(_reference.text.trim().replaceAll(',', '.'));
    final vUnits = UnitsScope.of(context);
    if (vSensor == null || vValue == null) {
      setState(() {
        _offset = null;
        _applied = false;
      });

      return;
    }
    // Le thermomètre de référence est saisi dans l'unité affichée ; les relevés sont en °C
    final vCelsius = vUnits.toCelsius(vValue);
    final vLast = vSensor.readings.reduce((pA, pB) => pA.at.isAfter(pB.at) ? pA : pB);
    setState(() {
      _offset = offsetFromReference(pLastRaw: vLast.temp, pReference: vCelsius);
      _applied = false;
    });
  }

  Future<void> _apply() async {
    final vSensor = _sensor;
    final vOffset = _offset;
    if (vSensor == null || vOffset == null || vOffset.abs() > offsetMax) {
      return;
    }
    await widget.house.setPlace(
      vSensor.name,
      widget.house.house.placeOf(vSensor.name).withOffset(vOffset),
    );
    if (mounted) {
      setState(() => _applied = true);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vSensor = _sensor;
    final vOffset = _offset;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: Icons.compass_calibration, text: vTexts.refCalibTitle),
        const SizedBox(height: 8),
        ExpandableText(vTexts.refCalibHint),
        if (vSensor == null)
          Text(vTexts.refCalibNoSensor, key: const Key('ref-calib-none'))
        else ...[
          DropdownButton<String>(
            key: const Key('ref-calib-sensor'),
            isExpanded: true,
            value: vSensor.name,
            items: [
              for (final vItem in widget.sensors)
                if (vItem.readings.isNotEmpty)
                  DropdownMenuItem(value: vItem.name, child: Text(vItem.title)),
            ],
            onChanged: (pName) => setState(() {
              _sensorName = pName;
              _offset = null;
              _applied = false;
            }),
          ),
          TextField(
            key: const Key('ref-calib-field'),
            controller: _reference,
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            decoration: InputDecoration(labelText: vTexts.refCalibField),
            onChanged: (_) => _compute(),
          ),
          if (vOffset != null) ...[
            const SizedBox(height: 8),
            if (vOffset.abs() > offsetMax)
              Text(
                vTexts.refCalibTooBig(vUnits.degrees(offsetMax)),
                key: const Key('ref-calib-too-big'),
              )
            else if (vOffset == 0)
              Text(vTexts.refCalibSame, key: const Key('ref-calib-same'))
            else ...[
              Text(
                vTexts.refCalibAdvice(vUnits.delta(vOffset)),
                key: const Key('ref-calib-advice'),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonal(
                  key: const Key('ref-calib-apply'),
                  onPressed: _apply,
                  child: ActionLabel(Icons.check, vTexts.careCalibApply),
                ),
              ),
            ],
          ],
          if (_applied) Text(vTexts.refCalibApplied, key: const Key('ref-calib-applied')),
        ],
      ],
    );
  }
}
