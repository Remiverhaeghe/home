import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/site_budget.dart';
import '../state/site_budget_controller.dart';
import 'site_budget_dialog.dart';

/// Dépenses de chantier d'une pièce, saisies à la main, avec leur total.
class SiteBudgetSection extends StatelessWidget {
  const SiteBudgetSection({
    super.key,
    required this.room,
    required this.controller,
    required this.now,
  });

  final String room;
  final SiteBudgetController controller;
  final DateTime now;

  Future<void> _add(BuildContext pContext) async {
    final vEntry = await showDialog<({String label, double amount})>(
      context: pContext,
      builder: (_) => const SiteBudgetDialog(),
    );
    if (vEntry != null) {
      await controller.add(now, room, vEntry.label, vEntry.amount);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vDate = DateFormat.yMMMd(vLocale);
    final vMoney = NumberFormat('0.00', vLocale);

    return ListenableBuilder(
      listenable: controller,
      builder: (pContext, _) {
        final vItems = itemsOfRoom(controller.items, room);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vTexts.siteBudgetTitle, style: Theme.of(pContext).textTheme.titleMedium),
            if (vItems.isEmpty)
              Text(vTexts.siteBudgetEmpty, key: const Key('budget-empty'))
            else ...[
              for (final vItem in vItems)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(vItem.label),
                  subtitle: Text(
                    '${vDate.format(vItem.at)} · ${vTexts.siteBudgetAmountValue(vMoney.format(vItem.amount))}',
                  ),
                  trailing: IconButton(
                    tooltip: vTexts.siteBudgetRemove,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => controller.remove(vItem),
                  ),
                ),
              Text(
                vTexts.siteBudgetTotal(vMoney.format(roomTotal(controller.items, room))),
                key: const Key('budget-total'),
              ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                key: const Key('budget-add'),
                onPressed: () => _add(pContext),
                child: Text(vTexts.siteBudgetAdd),
              ),
            ),
          ],
        );
      },
    );
  }
}
