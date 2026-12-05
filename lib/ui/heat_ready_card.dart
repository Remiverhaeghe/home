import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_up.dart';
import '../logic/reading.dart';
import '../logic/units.dart';
import '../state/ac_controller.dart';
import '../state/plan_controller.dart';
import '../state/sensors_controller.dart';
import 'icon_badge.dart';
import 'units_scope.dart';

/// « Prête à quelle heure ? » : pour une pièce, une température et une heure choisies, l'heure où
/// lancer le chauffage d'après les montées déjà mesurées dans cette pièce.
class HeatReadyCard extends StatefulWidget {
  const HeatReadyCard({
    super.key,
    required this.ac,
    required this.plan,
    required this.sensors,
    required this.now,
  });

  final AcController ac;
  final PlanController plan;
  final SensorsController sensors;
  final DateTime now;

  @override
  State<HeatReadyCard> createState() => _HeatReadyCardState();
}

class _HeatReadyCardState extends State<HeatReadyCard> {
  static const _step = 0.5;
  static const _lowest = 10.0;
  static const _highest = 30.0;

  int _room = 0;
  double? _target;
  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 0);

  /// Pièces qui ont une clim et un capteur : seules celles-là ont des montées à lire.
  List<({String title, double comfort, Sensor sensor})> _rooms() {
    final rRooms = <({String title, double comfort, Sensor sensor})>[];
    for (final vRoom in widget.plan.rooms) {
      final vUnit = widget.ac.units.where((pUnit) => pUnit.host == vRoom.acHost);
      if (vUnit.isEmpty) {
        continue;
      }
      final vSensor = widget.sensors.sensors.where(
        (pSensor) => pSensor.name == vUnit.first.sensorName,
      );
      if (vSensor.isNotEmpty) {
        rRooms.add((
          title: vSensor.first.title,
          comfort: vRoom.targets.comfort,
          sensor: vSensor.first,
        ));
      }
    }

    return rRooms;
  }

  Future<void> _pickTime() async {
    final vPicked = await showTimePicker(context: context, initialTime: _time);
    if (vPicked != null) {
      setState(() => _time = vPicked);
    }
  }

  @override
  Widget build(BuildContext pContext) => ListenableBuilder(
    listenable: Listenable.merge([widget.ac, widget.plan, widget.sensors]),
    builder: (pContext, _) => _content(pContext),
  );

  Widget _content(BuildContext pContext) {
    final vRooms = _rooms();
    if (vRooms.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vIndex = _room.clamp(0, vRooms.length - 1);
    final vChosen = vRooms[vIndex];
    final vTarget = _target ?? vChosen.comfort;

    return Card(
      key: const Key('heat-ready'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const IconBadge(icon: Icons.alarm, color: DeviceTones.plan),
                const SizedBox(width: 12),
                Expanded(child: Text(vTexts.heatReadyTitle, style: vTheme.titleMedium)),
              ],
            ),
            const SizedBox(height: 8),
            if (vRooms.length > 1)
              DropdownButton<int>(
                key: const Key('heat-ready-room'),
                value: vIndex,
                isExpanded: true,
                items: [
                  for (var vItem = 0; vItem < vRooms.length; vItem++)
                    DropdownMenuItem(value: vItem, child: Text(vRooms[vItem].title)),
                ],
                onChanged: (pValue) => setState(() {
                  _room = pValue ?? 0;
                  _target = null;
                }),
              ),
            Row(
              children: [
                IconButton(
                  key: const Key('heat-ready-less'),
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: vTarget - _step < _lowest
                      ? null
                      : () => setState(() => _target = vTarget - _step),
                ),
                Expanded(
                  child: Text(
                    vTexts.heatReadyTarget(vUnits.temp(vTarget)),
                    key: const Key('heat-ready-target'),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  key: const Key('heat-ready-more'),
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: vTarget + _step > _highest
                      ? null
                      : () => setState(() => _target = vTarget + _step),
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('heat-ready-time'),
                icon: const Icon(Icons.schedule),
                label: Text(vTexts.heatReadyTime(_time.format(pContext))),
                onPressed: _pickTime,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _result(vTexts, vUnits, vChosen.sensor, vTarget),
              key: const Key('heat-ready-result'),
            ),
          ],
        ),
      ),
    );
  }

  String _result(AppLocalizations pTexts, Units pUnits, Sensor pSensor, double pTarget) {
    final vNow = widget.now;
    var vReady = DateTime(vNow.year, vNow.month, vNow.day, _time.hour, _time.minute);
    if (!vReady.isAfter(vNow)) {
      vReady = vReady.add(const Duration(days: 1));
    }
    final vFrom = pSensor.last?.temp;
    if (vFrom == null) {
      return pTexts.heatReadyFew;
    }
    final vEstimate = heatEstimate(
      pRuns: heatRuns(pSensor.readings),
      pFrom: vFrom,
      pTarget: pTarget,
    );
    final vLead = vEstimate.lead;
    final vTarget = pUnits.temp(pTarget);

    return switch (vEstimate.reason) {
      HeatReason.notEnoughRuns => pTexts.heatReadyFew,
      HeatReason.neverReached => pTexts.heatReadyNever(vTarget),
      HeatReason.ok when vLead == null || vLead == Duration.zero => pTexts.heatReadyDone(vTarget),
      HeatReason.ok => _line(pTexts, pUnits, vTarget, vReady, vLead!, vEstimate.runs),
    };
  }

  String _line(
    AppLocalizations pTexts,
    Units pUnits,
    String pTarget,
    DateTime pReady,
    Duration pLead,
    int pRuns,
  ) {
    final vStart = pReady.subtract(pLead);
    if (!vStart.isAfter(widget.now)) {
      return pTexts.heatReadyNow(pTarget, pUnits.time(pReady), pLead.inMinutes);
    }

    return pTexts.heatReadyLine(
      pTarget,
      pUnits.time(pReady),
      pUnits.time(vStart),
      pLead.inMinutes,
      pRuns,
    );
  }
}
