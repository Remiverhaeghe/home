import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/air_health.dart';
import '../logic/house.dart';
import '../logic/reading.dart';
import '../logic/trends.dart';
import 'dashboard_title.dart';
import 'key_tiles.dart';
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
        childrenPadding: EdgeInsets.zero,
        children: [
          if (vRanking.isNotEmpty) ...[
            Row(
              children: [
                Icon(Icons.emoji_events_outlined, size: 20, color: vColors.good),
                const SizedBox(width: 8),
                Text(vTexts.roomsRankingTitle, style: vTheme.titleMedium),
                const SizedBox(width: 6),
                Tooltip(
                  message: vTexts.roomsRankingHint(vUnits.tempCompact(18), vUnits.tempCompact(24)),
                  child: Icon(
                    Icons.info_outline,
                    key: const Key('ranking-hint'),
                    size: 18,
                    semanticLabel: vTexts.roomsRankingHint(
                      vUnits.tempCompact(18),
                      vUnits.tempCompact(24),
                    ),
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
          // Des indicateurs plutôt que des phrases : une tuile par pièce, la valeur en gros
          if (vDew.isNotEmpty) ...[
            const SizedBox(height: 12),
            _head(Icons.water_drop_outlined, vColors.humidity, vTexts.roomsDewTitle, vTheme),
            const SizedBox(height: 6),
            KeyTileGrid(
              tiles: [
                for (final vRoom in vDew)
                  KeyTile(
                    icon: vRoom.risk ? Icons.warning_amber : Icons.check_circle_outline,
                    color: vRoom.risk ? Theme.of(pContext).colorScheme.error : vColors.good,
                    label: vRoom.name,
                    value: vUnits.temp(vRoom.dew),
                    detail: vRoom.risk ? vTexts.roomsDewTileRisk : vTexts.roomsDewTileOk,
                    valueKey: Key('dew-${vRoom.name}'),
                  ),
              ],
            ),
          ],
          if (vMold.isNotEmpty) ...[
            const SizedBox(height: 12),
            _head(
              Icons.blur_on,
              vColors.warning,
              vTexts.roomsMoldTitle,
              vTheme,
              pHint: vTexts.roomsMoldHint,
            ),
            const SizedBox(height: 6),
            KeyTileGrid(
              tiles: [
                for (final vRoom in vMold)
                  KeyTile(
                    icon: vRoom.risk ? Icons.warning_amber : Icons.check_circle_outline,
                    color: vRoom.risk ? Theme.of(pContext).colorScheme.error : vColors.good,
                    label: vRoom.name,
                    value: vTexts.roomsMoldTileValue(vNumber.format(vRoom.hours)),
                    detail: vTexts.roomsMoldTileDetail,
                    valueKey: Key('mold-${vRoom.name}'),
                  ),
              ],
            ),
          ],
          if (vTrends.isNotEmpty) ...[
            const SizedBox(height: 12),
            _head(Icons.trending_up, vColors.temperature, vTexts.roomsTrendTitle, vTheme),
            const SizedBox(height: 6),
            KeyTileGrid(
              tiles: [
                for (final vTrend in vTrends)
                  KeyTile(
                    icon: vTrend.points >= 0 ? Icons.arrow_upward : Icons.arrow_downward,
                    color: vTrend.points >= 0 ? vColors.good : vColors.warning,
                    label: vTrend.name,
                    value: vTexts.roomsRankingShare((vTrend.thisWeek * 100).round()),
                    detail: vTexts.roomsTrendTileDetail(
                      vTrend.points >= 0 ? '+${vTrend.points}' : '${vTrend.points}',
                    ),
                    valueKey: Key('trend-${vTrend.name}'),
                  ),
              ],
            ),
          ],
          if (vDegreeDays != null) ...[
            const SizedBox(height: 12),
            KeyTileGrid(
              tiles: [
                KeyTile(
                  hint: vTexts.roomsDegreeDaysHint(vUnits.tempCompact(18)),
                  icon: Icons.local_fire_department_outlined,
                  color: vColors.temperature,
                  label: vTexts.roomsHeatNeedLabel,
                  value: vTexts.roomsHeatNeedValue(
                    vNumber.format(vDegreeDays.value / vDegreeDays.days),
                  ),
                  detail: vTexts.roomsDegreeDays(
                    vNumber.format(vDegreeDays.value),
                    vDegreeDays.days,
                  ),
                  valueKey: const Key('degree-days'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  static Widget _head(
    IconData pIcon,
    Color pColor,
    String pText,
    TextTheme pTheme, {
    String? pHint,
  }) => Row(
    children: [
      Icon(pIcon, size: 20, color: pColor),
      const SizedBox(width: 8),
      Expanded(child: Text(pText, style: pTheme.titleMedium)),
      if (pHint != null) HintIcon(text: pHint),
    ],
  );
}
