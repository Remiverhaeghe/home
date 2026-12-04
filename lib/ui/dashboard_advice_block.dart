import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/day_advice.dart';
import '../logic/units.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Conseils du jour : gel ou chaleur annoncés, nuit plus froide que d'habitude.
class DashboardAdviceBlock extends StatelessWidget {
  const DashboardAdviceBlock({super.key, required this.advice});

  final List<DayAdvice> advice;

  String _line(AppLocalizations pTexts, Units pUnits, DayAdvice pAdvice) {
    final vText = switch (pAdvice.kind) {
      AdviceKind.frost => pTexts.dashAdviceFrost(pUnits.temp(pAdvice.value!)),
      AdviceKind.hot => pTexts.dashAdviceHot(pUnits.temp(pAdvice.value!)),
      AdviceKind.preheat => pTexts.dashAdvicePreheat(pAdvice.minutes!),
    };

    return pAdvice.today ? pTexts.dashAdviceToday(vText) : pTexts.dashAdviceTomorrow(vText);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Card(
      key: const Key('dash-advice'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.lightbulb_outline, text: vTexts.dashAdviceTitle),
            const SizedBox(height: 8),
            for (final vAdvice in advice) Text(_line(vTexts, vUnits, vAdvice)),
          ],
        ),
      ),
    );
  }
}
