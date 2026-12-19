import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/night_cooling.dart';
import '../logic/night_presence.dart';
import '../logic/open_window.dart';
import '../logic/opening_spread.dart';
import '../logic/reading.dart';
import '../logic/room_lag.dart';
import 'analysis_blocks.dart';
import 'dashboard_title.dart';
import 'key_tiles.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Ce que les courbes disent en plus des chiffres du jour : vitesse de refroidissement de nuit,
/// pièces qui se suivent avec un décalage, froid d'une fenêtre qui gagne les voisines, nuits qui
/// ressemblent à une présence. Chaque ligne est un indice, jamais un constat.
class CurveAnalysisSection extends StatelessWidget {
  const CurveAnalysisSection({
    super.key,
    required this.sensors,
    required this.now,
    this.outdoor = const [],
  });

  final List<Sensor> sensors;
  final DateTime now;

  /// Relevés de température extérieure (un par heure), du plus ancien au plus récent ; vide sans météo.
  final List<Reading> outdoor;

  /// Écart maximal entre un relevé de nuit et le relevé extérieur le plus proche.
  static const outdoorMaxGap = Duration(minutes: 90);

  double? _outdoorAt(DateTime pAt) {
    Reading? vNearest;
    for (final vReading in outdoor) {
      if (vNearest == null ||
          vReading.at.difference(pAt).abs() < vNearest.at.difference(pAt).abs()) {
        vNearest = vReading;
      }
    }

    return vNearest != null && vNearest.at.difference(pAt).abs() <= outdoorMaxGap
        ? vNearest.temp
        : null;
  }

  /// Au-delà, les paires de pièces comparées deviennent trop nombreuses pour un écran lisible.
  static const maxPairSensors = 6;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vColors = HomeColors.of(pContext);
    final vTiles = <KeyTile>[];
    final vLines = <Widget>[];
    void add(String pKey, String pText) =>
        vLines.add(InfoLine(icon: Icons.compare_arrows, textKey: Key(pKey), text: pText));

    for (final vSensor in sensors) {
      final vCooling = nightCooling(
        vSensor.readings,
        now,
        pOutdoor: outdoor.isEmpty ? null : _outdoorAt,
      );
      if (vCooling != null) {
        final vPerDegree = vCooling.perDegree;
        vTiles.add(
          KeyTile(
            icon: Icons.nightlight_outlined,
            label: vSensor.title,
            value: vTexts.tilePerHour(vUnits.delta(-vCooling.perHour)),
            detail: vPerDegree == null
                ? vTexts.tileNightsEnd(vCooling.nights)
                : vTexts.tilePerTenDegrees(vUnits.delta(-vPerDegree * 10)),
            color: vColors.humidity,
            valueKey: Key('curve-cooling-${vSensor.name}'),
          ),
        );
      }
      final vPresence = nightPresence(vSensor.readings, now);
      if (vPresence != null && vPresence.likely > 0) {
        vTiles.add(
          KeyTile(
            icon: Icons.bed_outlined,
            label: vSensor.title,
            value: vTexts.tileOutOf(vPresence.likely, vPresence.judged),
            detail: vTexts.tileOccupiedNights,
            color: vColors.temperature,
            valueKey: Key('curve-presence-${vSensor.name}'),
          ),
        );
      }
      for (final vWindow in openWindows(vSensor.readings, now)) {
        final vOthers = [
          for (final vOther in sensors)
            if (vOther.name != vSensor.name) vOther,
        ];
        final vSpread = openingSpread(vWindow, vOthers);
        if (vSpread.isNotEmpty) {
          add(
            'curve-spread-${vSensor.name}-${vWindow.since.millisecondsSinceEpoch}',
            vTexts.curveSpread(vSensor.title, vSpread.join(', ')),
          );
        }
      }
    }
    final vPaired = sensors.take(maxPairSensors).toList();
    for (var vFirst = 0; vFirst < vPaired.length; vFirst++) {
      for (var vSecond = vFirst + 1; vSecond < vPaired.length; vSecond++) {
        final vA = vPaired[vFirst];
        final vB = vPaired[vSecond];
        final vLag = roomLag(vA.readings, vB.readings, now);
        if (vLag == null) {
          continue;
        }
        final vKey = 'curve-lag-${vA.name}-${vB.name}';
        if (vLag.minutes == 0) {
          add(vKey, vTexts.curveLagNone(vA.title, vB.title));
        } else if (vLag.minutes > 0) {
          add(vKey, vTexts.curveLag(vB.title, vA.title, vLag.minutes));
        } else {
          add(vKey, vTexts.curveLag(vA.title, vB.title, -vLag.minutes));
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(
          icon: Icons.query_stats,
          text: vTexts.curveTitle,
          hint: vLines.isEmpty && vTiles.isEmpty ? null : vTexts.curveHint,
          hintKey: const Key('curve-hint'),
        ),
        const SizedBox(height: 8),
        if (vLines.isEmpty && vTiles.isEmpty)
          Text(vTexts.curveNone, key: const Key('curve-none'))
        else ...[
          if (vTiles.isNotEmpty) KeyTileGrid(tiles: vTiles),
          const SizedBox(height: 4),
          ...vLines,
        ],
      ],
    );
  }
}
