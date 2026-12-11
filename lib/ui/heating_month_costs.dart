import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/monthly_costs.dart';

/// Dépense de chauffage mois par mois : une barre par mois, proportionnelle à son total, et sous
/// elle ce que chaque pièce a coûté. Rien à montrer avant deux mois de relevés.
class HeatingMonthCosts extends StatelessWidget {
  const HeatingMonthCosts({super.key, required this.months, required this.names});

  final List<MonthCost> months;

  /// Nom de chaque clim, par adresse.
  final Map<String, String> names;

  @override
  Widget build(BuildContext pContext) {
    final vMax = months.fold<double>(
      0,
      (pMax, pMonth) => pMonth.total > pMax ? pMonth.total : pMax,
    );
    if (months.length < 2 || vMax <= 0) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vMoney = NumberFormat('0.00', vLocale);
    final vMonthName = DateFormat.yMMM(vLocale);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(vTexts.heatingMonthsTitle, style: Theme.of(pContext).textTheme.titleSmall),
          for (final vMonth in months) ...[
            const SizedBox(height: 8),
            Text(
              vTexts.heatingMonthsLine(
                vMonthName.format(vMonth.month),
                vMoney.format(vMonth.total),
              ),
            ),
            LinearProgressIndicator(value: vMonth.total / vMax),
            if (vMonth.byHost.length > 1)
              Text(
                [
                  for (final vEntry in vMonth.byHost.entries)
                    if (vEntry.value > 0)
                      '${names[vEntry.key] ?? vEntry.key} ${vMoney.format(vEntry.value)} €',
                ].join(' · '),
                style: Theme.of(pContext).textTheme.bodySmall,
              ),
          ],
        ],
      ),
    );
  }
}
