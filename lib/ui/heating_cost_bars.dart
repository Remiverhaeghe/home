import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';

/// Coût d'un appareil de chauffage sur la période.
typedef ApplianceCost = ({String name, double cost});

/// Qui coûte quoi : une barre par appareil, proportionnelle à son coût, avec sa part du total.
class HeatingCostBars extends StatelessWidget {
  const HeatingCostBars({super.key, required this.costs});

  final List<ApplianceCost> costs;

  @override
  Widget build(BuildContext pContext) {
    final vTotal = costs.fold<double>(0, (pSum, pCost) => pSum + pCost.cost);
    if (costs.length < 2 || vTotal <= 0) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vMoney = NumberFormat('0.00', Localizations.localeOf(pContext).toString());
    final vSorted = [...costs]..sort((pA, pB) => pB.cost.compareTo(pA.cost));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(vTexts.heatingBarsTitle, style: Theme.of(pContext).textTheme.titleSmall),
          for (final vCost in vSorted) ...[
            const SizedBox(height: 6),
            Text(
              vTexts.heatingBarsLine(
                vCost.name,
                vMoney.format(vCost.cost),
                (vCost.cost / vTotal * 100).round(),
              ),
            ),
            LinearProgressIndicator(value: vCost.cost / vSorted.first.cost),
          ],
        ],
      ),
    );
  }
}
