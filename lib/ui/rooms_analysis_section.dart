import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/air_health.dart';
import '../logic/house.dart';
import '../logic/reading.dart';
import '../logic/trends.dart';
import 'room_icons_scope.dart';
import 'theme.dart';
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
    final vColors = HomeColors.of(pContext);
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
                Icon(Icons.emoji_events_outlined, size: 20, color: vColors.good),
                const SizedBox(width: 8),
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
                    RoomIcon(vRoom.name, size: 16),
                    const SizedBox(width: 4),
                    SizedBox(width: 96, child: Text(vRoom.name, overflow: TextOverflow.ellipsis)),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: vRoom.share.clamp(0, 1),
                        color: vRoom.share >= 0.7
                            ? vColors.good
                            : vRoom.share >= 0.4
                            ? vColors.temperature
                            : vColors.warning,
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
            _head(Icons.water_drop_outlined, vColors.humidity, vTexts.roomsDewTitle, vTheme),
            for (final vRoom in vDew)
              _line(
                pContext,
                vRoom.risk ? Icons.warning_amber : Icons.check_circle_outline,
                vRoom.risk ? Theme.of(pContext).colorScheme.error : vColors.good,
                vRoom.risk
                    ? vTexts.roomsDewRisk(vRoom.name, vUnits.temp(vRoom.dew))
                    : vTexts.roomsDewLine(vRoom.name, vUnits.temp(vRoom.dew)),
                Key('dew-${vRoom.name}'),
                pRisk: vRoom.risk,
              ),
          ],
          if (vMold.isNotEmpty) ...[
            const SizedBox(height: 12),
            _head(Icons.blur_on, vColors.warning, vTexts.roomsMoldTitle, vTheme),
            for (final vRoom in vMold)
              _line(
                pContext,
                vRoom.risk ? Icons.warning_amber : Icons.check_circle_outline,
                vRoom.risk ? Theme.of(pContext).colorScheme.error : vColors.good,
                vTexts.roomsMoldLine(vRoom.name, vNumber.format(vRoom.hours)),
                Key('mold-${vRoom.name}'),
                pRisk: vRoom.risk,
              ),
            Text(vTexts.roomsMoldHint, style: vTheme.bodySmall),
          ],
          if (vTrends.isNotEmpty) ...[
            const SizedBox(height: 12),
            _head(Icons.trending_up, vColors.temperature, vTexts.roomsTrendTitle, vTheme),
            for (final vTrend in vTrends)
              _line(
                pContext,
                vTrend.points >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
                vTrend.points >= 0 ? vColors.good : vColors.warning,
                vTexts.roomsTrendLine(
                  vTrend.name,
                  (vTrend.thisWeek * 100).round(),
                  vTrend.points >= 0 ? '+${vTrend.points}' : '${vTrend.points}',
                ),
                Key('trend-${vTrend.name}'),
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

  static Widget _head(IconData pIcon, Color pColor, String pText, TextTheme pTheme) => Row(
    children: [
      Icon(pIcon, size: 20, color: pColor),
      const SizedBox(width: 8),
      Expanded(child: Text(pText, style: pTheme.titleMedium)),
    ],
  );

  /// Une ligne par pièce, avec une icône colorée et le texte en rouge quand il y a risque.
  static Widget _line(
    BuildContext pContext,
    IconData pIcon,
    Color pColor,
    String pText,
    Key pKey, {
    bool pRisk = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(pIcon, size: 16, color: pColor),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            pText,
            key: pKey,
            style: pRisk ? TextStyle(color: Theme.of(pContext).colorScheme.error) : null,
          ),
        ),
      ],
    ),
  );
}
