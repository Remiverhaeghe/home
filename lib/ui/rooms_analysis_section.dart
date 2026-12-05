import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/air_health.dart';
import '../logic/house.dart';
import '../logic/reading.dart';
import '../logic/trends.dart';
import 'units_scope.dart';

/// Analyses qui comparent les pièces : classement de confort sur 7 jours, marge au point de rosée
/// et degrés-jours de chauffage avec la météo extérieure.
class RoomsAnalysisSection extends StatelessWidget {
  const RoomsAnalysisSection({
    super.key,
    required this.sensors,
    required this.house,
    required this.now,
    this.outdoor = const [],
  });

  final List<Sensor> sensors;
  final House house;
  final DateTime now;
  final List<Reading> outdoor;

  @override
  Widget build(BuildContext pContext) {
    final vRanking = comfortRanking(sensors, house, now);
    final vDew = dewByRoom(sensors, house, now);
    final vDegreeDays = degreeDays(outdoor, now);
    final vMold = moldRooms(sensors, house, now);
    final vTrends = comfortTrends(sensors, house, now);
    if (vRanking.isEmpty &&
        vDew.isEmpty &&
        vDegreeDays == null &&
        vMold.isEmpty &&
        vTrends.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vNumber = NumberFormat('0', Localizations.localeOf(pContext).toString());

    final vRisk = vDew.any((pRoom) => pRoom.risk) || vMold.any((pRoom) => pRoom.risk);

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: ExpansionTile(
        key: const Key('rooms-analysis'),
        leading: Icon(
          vRisk ? Icons.warning_amber_rounded : Icons.insights_outlined,
          color: vRisk ? Theme.of(pContext).colorScheme.error : null,
        ),
        title: Text(vTexts.roomsAnalysisTitle),
        subtitle: vRisk
            ? Text(
                vTexts.roomsAnalysisRisk,
                style: TextStyle(color: Theme.of(pContext).colorScheme.error),
              )
            : null,
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          if (vRanking.isNotEmpty) ...[
            Row(
              children: [
                Text(vTexts.roomsRankingTitle, style: vTheme.titleMedium),
                const SizedBox(width: 6),
                Tooltip(
                  message: vTexts.roomsRankingHint,
                  child: Icon(
                    Icons.info_outline,
                    key: const Key('ranking-hint'),
                    size: 18,
                    semanticLabel: vTexts.roomsRankingHint,
                  ),
                ),
              ],
            ),
            for (final vRoom in vRanking)
              Padding(
                key: Key('ranking-${vRoom.name}'),
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(width: 96, child: Text(vRoom.name, overflow: TextOverflow.ellipsis)),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: vRoom.share.clamp(0, 1),
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    SizedBox(
                      width: 52,
                      child: Text(
                        vTexts.roomsRankingShare((vRoom.share * 100).round()),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (vDew.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(vTexts.roomsDewTitle, style: vTheme.titleMedium),
            for (final vRoom in vDew)
              Text(
                vRoom.risk
                    ? vTexts.roomsDewRisk(vRoom.name, vUnits.temp(vRoom.dew))
                    : vTexts.roomsDewLine(vRoom.name, vUnits.temp(vRoom.dew)),
                key: Key('dew-${vRoom.name}'),
                style: vRoom.risk ? TextStyle(color: Theme.of(pContext).colorScheme.error) : null,
              ),
          ],
          if (vMold.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(vTexts.roomsMoldTitle, style: vTheme.titleMedium),
            for (final vRoom in vMold)
              Text(
                vTexts.roomsMoldLine(vRoom.name, vNumber.format(vRoom.hours)),
                key: Key('mold-${vRoom.name}'),
                style: vRoom.risk ? TextStyle(color: Theme.of(pContext).colorScheme.error) : null,
              ),
            Text(vTexts.roomsMoldHint, style: vTheme.bodySmall),
          ],
          if (vTrends.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(vTexts.roomsTrendTitle, style: vTheme.titleMedium),
            for (final vTrend in vTrends)
              Text(
                vTexts.roomsTrendLine(
                  vTrend.name,
                  (vTrend.thisWeek * 100).round(),
                  vTrend.points >= 0 ? '+${vTrend.points}' : '${vTrend.points}',
                ),
                key: Key('trend-${vTrend.name}'),
              ),
          ],
          if (vDegreeDays != null) ...[
            const SizedBox(height: 12),
            Text(
              vTexts.roomsDegreeDays(vNumber.format(vDegreeDays.value), vDegreeDays.days),
              key: const Key('degree-days'),
            ),
            Text(vTexts.roomsDegreeDaysHint, style: vTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}
