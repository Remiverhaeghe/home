import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/drying.dart';
import '../logic/reading.dart';
import '../logic/reminders.dart';
import '../state/drying_controller.dart';
import '../storage/background_files.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'key_tiles.dart';
import 'theme.dart';

/// Suivi du séchage d'une chape ou d'un enduit sur la fiche d'une pièce : l'humidité de l'air
/// baisse-t-elle encore ? Le texte rappelle que l'air n'est pas le matériau.
class DryingSection extends StatelessWidget {
  const DryingSection({
    super.key,
    required this.room,
    required this.readings,
    required this.controller,
    required this.now,
    this.files,
  });

  final String room;

  /// Relevés des capteurs de la pièce.
  final List<Reading> readings;
  final DryingController controller;
  final DateTime now;

  /// Fichiers où vit le carnet d'entretien ; sans eux, pas de rappel.
  final BackgroundFiles? files;

  /// Un rappel du carnet d'entretien dans [pDays] jours : aller voir si la chape est prête. Un
  /// rappel du même nom est remplacé.
  Future<void> _remind(BuildContext pContext, int pDays) async {
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vTexts = AppLocalizations.of(pContext);
    final vName = vTexts.dryingReminderName(room);
    final vKnown = await files!.loadReminders();
    await files!.saveReminders([
      for (final vReminder in vKnown)
        if (vReminder.name != vName) vReminder,
      Reminder(name: vName, everyDays: pDays, lastDone: now),
    ]);
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.dryingReminderSet(pDays))));
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vLocale = Localizations.localeOf(pContext).toString();
    final vDate = DateFormat.yMMMd(vLocale);
    final vPoints = NumberFormat('0.0', vLocale);

    return ListenableBuilder(
      listenable: controller,
      builder: (pContext, _) {
        final vSince = controller.since(room);
        final vResult = vSince == null ? null : dryingTrend(readings, vSince, now);
        final vColors = HomeColors.of(pContext);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.water_drop_outlined, text: vTexts.dryingTitle),
            if (vSince == null)
              Text(vTexts.dryingOff, key: const Key('drying-off'))
            else ...[
              const SizedBox(height: 8),
              KeyTileGrid(
                tiles: [
                  KeyTile(
                    icon: Icons.event,
                    label: vTexts.tileDryingSince,
                    value: vDate.format(vSince),
                    color: vColors.humidity,
                    valueKey: const Key('drying-since'),
                  ),
                  KeyTile(
                    icon: switch (vResult!.trend) {
                      DryingTrend.dropping => Icons.trending_down,
                      DryingTrend.rising => Icons.trending_up,
                      DryingTrend.stable => Icons.trending_flat,
                      DryingTrend.tooEarly => Icons.hourglass_empty,
                    },
                    label: vTexts.tileAirHumidity,
                    value: switch (vResult.trend) {
                      DryingTrend.tooEarly => vTexts.tileNotYet,
                      DryingTrend.stable => vTexts.tileStable,
                      DryingTrend.dropping => vTexts.tilePointsPerDay(
                        '−${vPoints.format(vResult.perDay!.abs())}',
                      ),
                      DryingTrend.rising => vTexts.tilePointsPerDay(
                        '+${vPoints.format(vResult.perDay!.abs())}',
                      ),
                    },
                    detail: switch (vResult.trend) {
                      DryingTrend.tooEarly => vTexts.tileDryingTooEarly,
                      DryingTrend.dropping => vTexts.tileDryingDropping,
                      DryingTrend.stable => vTexts.tileDryingStable,
                      DryingTrend.rising => vTexts.tileDryingRising,
                    },
                    color: vResult.trend == DryingTrend.rising ? vColors.warning : vColors.humidity,
                    valueKey: const Key('drying-trend'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(vTexts.dryingLimit, style: vTheme.bodySmall),
              if (files != null)
                Wrap(
                  spacing: 8,
                  children: [
                    for (final vDays in const [7, 14, 30])
                      ActionChip(
                        key: Key('drying-remind-$vDays'),
                        label: Text(vTexts.dryingRemindIn(vDays)),
                        onPressed: () => _remind(pContext, vDays),
                      ),
                  ],
                ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: vSince == null
                  ? OutlinedButton(
                      key: const Key('drying-start'),
                      onPressed: () => controller.start(room, now),
                      child: ActionLabel(Icons.play_arrow, vTexts.dryingStart),
                    )
                  : TextButton(
                      key: const Key('drying-stop'),
                      onPressed: () => controller.stop(room),
                      child: ActionLabel(Icons.stop, vTexts.dryingStop),
                    ),
            ),
          ],
        );
      },
    );
  }
}
