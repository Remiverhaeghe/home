import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/home_status.dart';
import '../logic/room_link.dart';
import '../logic/why_cold.dart';
import 'dashboard_title.dart';
import 'room_icons_scope.dart';
import 'units_scope.dart';

/// Une ligne d'état en tête de l'accueil : alertes en cours, clims allumées, poêle, tendance de la
/// semaine. Sans rien à dire, elle le dit en une phrase.
class DashboardStatusStrip extends StatelessWidget {
  const DashboardStatusStrip({super.key, required this.status});

  final HomeStatus status;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTrend = status.trend;

    return Card(
      key: const Key('dash-status'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: status.isEmpty && status.lowest == null
            ? Text(vTexts.dashStatusQuiet)
            : Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (status.lowest != null && status.highest != null)
                    Chip(
                      key: const Key('dash-status-range'),
                      avatar: const Icon(Icons.thermostat, size: 18),
                      label: Text(
                        vTexts.dashStatusRange(
                          vUnits.temp(status.lowest!),
                          vUnits.temp(status.highest!),
                        ),
                      ),
                    ),
                  if (status.alerts > 0)
                    Chip(
                      key: const Key('dash-status-alerts'),
                      avatar: const Icon(Icons.warning_amber_outlined, size: 18),
                      label: Text(vTexts.dashStatusAlerts(status.alerts)),
                    ),
                  if (status.climsOn > 0)
                    Chip(
                      key: const Key('dash-status-clims'),
                      avatar: const Icon(Icons.ac_unit, size: 18),
                      label: Text(vTexts.dashStatusClims(status.climsOn)),
                    ),
                  if (status.stoveOn == true)
                    Chip(
                      key: const Key('dash-status-stove'),
                      avatar: const Icon(Icons.local_fire_department_outlined, size: 18),
                      label: Text(vTexts.dashStatusStove),
                    ),
                  if (vTrend?.delta != null)
                    Chip(
                      key: const Key('dash-status-trend'),
                      avatar: const Icon(Icons.trending_up, size: 18),
                      label: Text(vTexts.dashStatusTrend(vUnits.delta(vTrend!.delta!))),
                    ),
                  if (status.isEmpty) Text(vTexts.dashStatusQuiet),
                ],
              ),
      ),
    );
  }
}

/// Les pièces sous 19 °C, les plus froides d'abord, avec la cause quand les relevés en donnent une.
/// Un toucher ouvre la fiche de la pièce.
class DashboardColdBlock extends StatelessWidget {
  const DashboardColdBlock({super.key, required this.rooms, required this.links});

  final List<ColdRoom> rooms;

  /// Reçoit la pièce demandée ; l'écran des capteurs ouvre la fiche par-dessus l'accueil.
  final ValueNotifier<RoomRequest?>? links;

  String _cause(AppLocalizations pTexts, ColdFinding pFound) => switch (pFound.cause) {
    ColdCause.windowOpen => pTexts.dashColdWindow,
    ColdCause.outdoorCold => pTexts.dashColdOutdoor,
    ColdCause.coolsFast => pTexts.dashColdFast,
    ColdCause.slowHeating => pTexts.dashColdSlow,
  };

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Card(
      key: const Key('dash-cold'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.thermostat, text: vTexts.dashColdTitle),
            const SizedBox(height: 8),
            if (rooms.isEmpty) Text(vTexts.dashColdNone(UnitsScope.of(pContext).tempCompact(19))),
            for (final vRoom in rooms)
              ListTile(
                key: Key('dash-cold-${vRoom.room}'),
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: RoomIcon(vRoom.room),
                title: Text('${vRoom.room} · ${vUnits.temp(vRoom.temp)}'),
                subtitle: vRoom.causes.isEmpty
                    ? null
                    : Text(vRoom.causes.map((pFound) => _cause(vTexts, pFound)).join(' ')),
                onTap: links == null ? null : () => links!.value = RoomRequest(vRoom.room),
              ),
          ],
        ),
      ),
    );
  }
}
