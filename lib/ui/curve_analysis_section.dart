import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/night_cooling.dart';
import '../logic/night_presence.dart';
import '../logic/open_window.dart';
import '../logic/opening_spread.dart';
import '../logic/reading.dart';
import '../logic/room_lag.dart';
import 'dashboard_title.dart';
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
    final vTheme = Theme.of(pContext).textTheme;
    final vLines = <Widget>[];
    void add(String pKey, String pText) => vLines.add(
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(pText, key: Key(pKey)),
      ),
    );

    for (final vSensor in sensors) {
      final vCooling = nightCooling(
        vSensor.readings,
        now,
        pOutdoor: outdoor.isEmpty ? null : _outdoorAt,
      );
      if (vCooling != null) {
        add(
          'curve-cooling-${vSensor.name}',
          vTexts.curveCooling(vSensor.title, vUnits.delta(-vCooling.perHour), vCooling.nights),
        );
        final vPerDegree = vCooling.perDegree;
        if (vPerDegree != null) {
          add(
            'curve-cooling-degree-${vSensor.name}',
            vTexts.curveCoolingDegree(vSensor.title, vUnits.delta(-vPerDegree * 10)),
          );
        }
      }
      final vPresence = nightPresence(vSensor.readings, now);
      if (vPresence != null && vPresence.likely > 0) {
        add(
          'curve-presence-${vSensor.name}',
          vTexts.curvePresence(vSensor.title, vPresence.likely, vPresence.judged),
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
        DashboardTitle(icon: Icons.query_stats, text: vTexts.curveTitle),
        const SizedBox(height: 8),
        if (vLines.isEmpty)
          Text(vTexts.curveNone, key: const Key('curve-none'))
        else ...[
          Text(vTexts.curveHint),
          const SizedBox(height: 8),
          ...vLines,
        ],
      ],
    );
  }
}
