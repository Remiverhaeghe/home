import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/clim_timers.dart';
import '../logic/onecta_account.dart';
import '../state/onecta_controller.dart';
import '../storage/clim_timer_store.dart';

/// Requêtes Onecta du jour à partir desquelles on prévient (sur 200 permises).
const onectaQuotaWarning = 150;

/// En tête du pilotage : requêtes du cloud Onecta consommées aujourd'hui et programmations
/// horaires qui restent à jouer.
class ClimStatusSection extends StatelessWidget {
  const ClimStatusSection({super.key, this.onecta, this.timers, required this.clock});

  final OnectaController? onecta;
  final ClimTimerStore? timers;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vUsed = onecta?.usedToday;
    final vCloud = onecta?.clims.isNotEmpty ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (vCloud && vUsed != null)
          Text(
            vUsed >= onectaQuotaWarning
                ? vTexts.onectaQuotaHigh(vUsed, OnectaBudget.limit)
                : vTexts.onectaQuota(vUsed, OnectaBudget.limit),
            style: vTheme.textTheme.bodySmall?.copyWith(
              color: vUsed >= onectaQuotaWarning ? vTheme.colorScheme.error : null,
            ),
          ),
        if (timers != null)
          FutureBuilder<List<ClimTimer>>(
            future: timers!.load(),
            builder: (pContext, pSnapshot) {
              final vNext = upcomingTimers(pSnapshot.data ?? const [], clock());
              if (vNext.isEmpty) {
                return const SizedBox.shrink();
              }

              return Text(
                vTexts.timersNext(
                  [for (final vTimer in vNext.take(3)) vTimer.timeLabel].join(', '),
                  vNext.length,
                ),
                style: vTheme.textTheme.bodySmall,
              );
            },
          ),
      ],
    );
  }
}
