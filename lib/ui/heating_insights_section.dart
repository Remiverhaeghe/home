import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/cost_checks.dart';
import '../logic/energy_insights.dart';
import '../logic/insights.dart';
import '../logic/pellet_runs.dart' show keptRunDays;
import '../logic/probes.dart';
import '../logic/room_spots.dart';
import '../state/ac_controller.dart';
import '../state/house_controller.dart';
import '../state/pellet_controller.dart';
import '../state/sensors_controller.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Lectures croisées du bilan chauffage : coût par pièce, saison, prix du kWh, consigne du poêle
/// et avance de préchauffage. Une ligne n'apparaît que si Home a de quoi la calculer.
class HeatingInsightsSection extends StatelessWidget {
  const HeatingInsightsSection({
    super.key,
    required this.ac,
    required this.now,
    this.pellet,
    this.sensors,
    this.house,
  });

  final AcController ac;
  final PelletController? pellet;
  final SensorsController? sensors;
  final HouseController? house;
  final DateTime now;

  /// Consigne conseillée au poêle d'après la moyenne des capteurs de sa pièce, sans sa propre sonde.
  double? _stoveAdvice() {
    final vState = pellet?.state;
    final vHouse = house?.house;
    if (vState == null || vHouse == null || sensors == null) {
      return null;
    }
    final vRoom = vHouse.placeOf(stoveProbeId).room.trim();
    if (vRoom.isEmpty) {
      return null;
    }
    final vSpots = roomSpots(
      pSensors: sensors!.sensors,
      pProbes: const ProbeLog(),
      pProbeNames: const {},
      pHouse: vHouse,
      pNow: now,
    ).where((pRoom) => pRoom.room == vRoom);
    final vMean = vSpots.isEmpty ? null : vSpots.first.mean;
    if (vMean == null) {
      return null;
    }

    return stoveTargetAdvice(pTarget: vState.targetC, pProbeTemp: vState.roomC, pRoomMean: vMean);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vMoney = NumberFormat('0.00', vLocale);
    final vHours = NumberFormat('0.0', vLocale);
    final vTheme = Theme.of(pContext).textTheme;
    final vRooms = house == null
        ? const <String, double>{}
        : costByRoom(pUnits: ac.units, pRuns: ac.runs, pHouse: house!.house, pDays: 30, pNow: now);
    final vSeason = seasonReport(
      pUnits: ac.units,
      pRuns: ac.runs,
      pPellet: pellet?.stove == null ? null : pellet!.runs,
      pNow: now,
    );
    final vPrices = pellet == null ? null : fuelPrices(pellet!.runs, ac.runs);
    final vAdvice = _stoveAdvice();
    final vLeads = <(String, Duration)>[];
    for (final vSensor in sensors?.sensors ?? const []) {
      final vLead = preheatLead(heatingTime(vSensor.readings), 2);
      if (vLead != null) {
        vLeads.add((vSensor.title, vLead));
      }
    }

    final vHosts = [for (final vUnit in ac.units) vUnit.host];
    final vDrifts = <(String, double)>[];
    for (final vUnit in ac.units) {
      final vDrift = runDrift(ac.runs.logOf(vUnit.host), now);
      if (vDrift != null && isDriftAlert(vDrift)) {
        vDrifts.add((vUnit.name, vDrift));
      }
    }
    var vShift = 0.0;
    for (final vHost in vHosts) {
      vShift += offPeakShiftSaving(ac.runs, vHost, 30, now) ?? 0;
    }
    final vMonthSpent = vHosts.isEmpty ? null : ac.runs.totalCost(vHosts, now.day, now);
    final vProjection = vMonthSpent == null ? null : monthProjection(vMonthSpent, now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        DashboardTitle(icon: Icons.bolt, text: vTexts.energyTitle),
        if (vRooms.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(vTexts.energyRoomsTitle, style: vTheme.titleSmall),
          for (final vEntry in vRooms.entries)
            Text(
              vTexts.energyRoomLine(
                vEntry.key.isEmpty ? vTexts.energyNoRoom : vEntry.key,
                vMoney.format(vEntry.value),
              ),
              key: Key('energy-room-${vEntry.key}'),
            ),
        ],
        const SizedBox(height: 8),
        Text(
          vTexts.energySeason(
            vSeason.days,
            vHours.format(vSeason.climHours),
            vHours.format(vSeason.stoveHours),
          ),
          key: const Key('energy-season'),
        ),
        if (vSeason.cost != null) Text(vTexts.energySeasonCost(vMoney.format(vSeason.cost!))),
        if (vSeason.truncated)
          Text(vTexts.energySeasonPartial(keptRunDays), style: vTheme.bodySmall),
        if (vPrices != null) ...[
          const SizedBox(height: 8),
          Text(
            vTexts.energyFuel(vMoney.format(vPrices.pellet), vMoney.format(vPrices.electric)),
            key: const Key('energy-fuel'),
          ),
          Text(vTexts.energyFuelHint, style: vTheme.bodySmall),
        ],
        if (vAdvice != null) ...[
          const SizedBox(height: 8),
          Text(
            vTexts.energyStoveAdvice(vUnits.temp(vAdvice)),
            key: const Key('energy-stove-advice'),
          ),
        ],
        if (vProjection != null) ...[
          const SizedBox(height: 8),
          Text(
            vTexts.energyProjection(vMoney.format(vProjection)),
            key: const Key('energy-projection'),
          ),
        ],
        for (final vDrift in vDrifts)
          Text(
            vTexts.energyDriftLine(
              vDrift.$1,
              (vDrift.$2 * 100).round().abs(),
              vDrift.$2 > 0 ? 'more' : 'less',
            ),
            key: Key('energy-drift-${vDrift.$1}'),
          ),
        if (vShift > 0) ...[
          const SizedBox(height: 8),
          Text(vTexts.energyShift(vMoney.format(vShift)), key: const Key('energy-shift')),
          Text(vTexts.energyShiftHint, style: vTheme.bodySmall),
        ],
        if (vLeads.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(vTexts.energyPreheatTitle, style: vTheme.titleSmall),
          for (final vLead in vLeads)
            Text(
              vTexts.energyPreheatLine(vLead.$1, vLead.$2.inMinutes),
              key: Key('energy-preheat-${vLead.$1}'),
            ),
        ],
      ],
    );
  }
}
