import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/drying.dart';
import '../logic/reading.dart';
import '../state/drying_controller.dart';

/// Suivi du séchage d'une chape ou d'un enduit sur la fiche d'une pièce : l'humidité de l'air
/// baisse-t-elle encore ? Le texte rappelle que l'air n'est pas le matériau.
class DryingSection extends StatelessWidget {
  const DryingSection({
    super.key,
    required this.room,
    required this.readings,
    required this.controller,
    required this.now,
  });

  final String room;

  /// Relevés des capteurs de la pièce.
  final List<Reading> readings;
  final DryingController controller;
  final DateTime now;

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

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vTexts.dryingTitle, style: vTheme.titleMedium),
            if (vSince == null)
              Text(vTexts.dryingOff, key: const Key('drying-off'))
            else ...[
              Text(vTexts.dryingSince(vDate.format(vSince)), key: const Key('drying-since')),
              Text(switch (vResult!.trend) {
                DryingTrend.tooEarly => vTexts.dryingTooEarly,
                DryingTrend.dropping => vTexts.dryingDropping(
                  vPoints.format(vResult.perDay!.abs()),
                ),
                DryingTrend.stable => vTexts.dryingStable,
                DryingTrend.rising => vTexts.dryingRising(vPoints.format(vResult.perDay!.abs())),
              }, key: const Key('drying-trend')),
              Text(vTexts.dryingLimit, style: vTheme.bodySmall),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: vSince == null
                  ? OutlinedButton(
                      key: const Key('drying-start'),
                      onPressed: () => controller.start(room, now),
                      child: Text(vTexts.dryingStart),
                    )
                  : TextButton(
                      key: const Key('drying-stop'),
                      onPressed: () => controller.stop(room),
                      child: Text(vTexts.dryingStop),
                    ),
            ),
          ],
        );
      },
    );
  }
}
