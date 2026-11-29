import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/site_budget.dart';
import '../state/site_budget_controller.dart';

/// Budget de toute la maison, en tête de l'écran des pièces : dépensé, prévu, reste. Rien ne
/// s'affiche tant qu'aucune dépense ni aucun budget prévu n'est saisi.
class HouseBudgetCard extends StatelessWidget {
  const HouseBudgetCard({super.key, required this.controller});

  final SiteBudgetController controller;

  @override
  Widget build(BuildContext pContext) {
    return ListenableBuilder(
      listenable: controller,
      builder: (pContext, _) {
        final vBudget = houseBudget(controller.data);
        if (vBudget == null) {
          return const SizedBox.shrink();
        }
        final vTexts = AppLocalizations.of(pContext);
        final vMoney = NumberFormat('0.00', Localizations.localeOf(pContext).toString());
        final vRest = vBudget.remaining;

        return Card(
          key: const Key('house-budget'),
          child: ListTile(
            title: Text(vTexts.houseBudgetTitle),
            subtitle: Text(
              vRest == null
                  ? vTexts.houseBudgetSpent(vMoney.format(vBudget.spent), vBudget.rooms)
                  : vRest >= 0
                  ? vTexts.houseBudgetLeft(
                      vMoney.format(vBudget.spent),
                      vMoney.format(vBudget.planned),
                      vMoney.format(vRest),
                    )
                  : vTexts.houseBudgetOver(
                      vMoney.format(vBudget.spent),
                      vMoney.format(vBudget.planned),
                      vMoney.format(-vRest),
                    ),
            ),
          ),
        );
      },
    );
  }
}
