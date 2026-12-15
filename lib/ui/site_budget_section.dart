import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/site_budget.dart';
import '../state/site_budget_controller.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'site_budget_dialog.dart';
import 'site_budget_planned_dialog.dart';

/// Dépenses de chantier d'une pièce, saisies à la main, avec leur total, le budget prévu et ce
/// qu'il en reste.
class SiteBudgetSection extends StatelessWidget {
  const SiteBudgetSection({
    super.key,
    required this.room,
    required this.controller,
    required this.now,
    this.saveFile,
  });

  final String room;
  final SiteBudgetController controller;
  final DateTime now;

  /// Enregistre un fichier ; sans lui, pas d'export CSV.
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;

  Future<void> _add(BuildContext pContext) async {
    final vEntry = await showDialog<BudgetEntry>(
      context: pContext,
      builder: (_) => SiteBudgetDialog(quotes: controller.quotes),
    );
    if (vEntry != null) {
      await controller.add(
        now,
        room,
        vEntry.label,
        vEntry.amount,
        pKind: vEntry.kind,
        pQuote: vEntry.quote,
      );
    }
  }

  Future<void> _plan(BuildContext pContext) async {
    final vAmount = await showDialog<double>(
      context: pContext,
      builder: (_) => SiteBudgetPlannedDialog(current: controller.data.planned[room]),
    );
    if (vAmount != null) {
      await controller.setPlanned(room, vAmount);
    }
  }

  /// Propose d'enregistrer une copie du devis joint : un PDF s'ouvre avec l'appli du téléphone.
  Future<void> _saveQuote(BuildContext pContext, String pName) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vDone = await controller.quotes!.export(pName);
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(
      SnackBar(content: Text(vDone ? vTexts.siteBudgetQuoteSaved : vTexts.siteBudgetQuoteMissing)),
    );
  }

  Future<void> _export(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vBytes = Uint8List.fromList(utf8.encode(siteBudgetCsv(controller.items)));
    if (await saveFile!('home-budget-chantier.csv', vBytes)) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.siteBudgetCsvSaved)));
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
        final vKinds = totalsByKind(vItems);
        final vPlanned = controller.data.planned[room];
        final vRest = remaining(controller.data, room);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(
              icon: Icons.account_balance_wallet_outlined,
              text: vTexts.siteBudgetTitle,
            ),
            if (vItems.isEmpty)
              Text(vTexts.siteBudgetEmpty, key: const Key('budget-empty'))
            else ...[
              for (final vItem in vItems)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(vItem.label),
                  subtitle: Text(
                    '${vDate.format(vItem.at)} · ${expenseKindName(vTexts, vItem.kind)} · '
                    '${vTexts.siteBudgetAmountValue(vMoney.format(vItem.amount))}',
                  ),
                  trailing: Wrap(
                    children: [
                      if (vItem.quote != null && controller.quotes != null)
                        IconButton(
                          key: Key('budget-quote-open-${vItem.id}'),
                          tooltip: vTexts.siteBudgetQuoteSave,
                          icon: const Icon(Icons.attach_file),
                          onPressed: () => _saveQuote(pContext, vItem.quote!),
                        ),
                      IconButton(
                        tooltip: vTexts.siteBudgetRemove,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => controller.remove(vItem),
                      ),
                    ],
                  ),
                ),
              Text(
                vTexts.siteBudgetTotal(vMoney.format(roomTotal(controller.items, room))),
                key: const Key('budget-total'),
              ),
              if (vKinds.length > 1)
                for (final vKind in ExpenseKind.values)
                  if (vKinds.containsKey(vKind))
                    Text(
                      vTexts.siteBudgetByKind(
                        expenseKindName(vTexts, vKind),
                        vMoney.format(vKinds[vKind]),
                      ),
                    ),
            ],
            if (vPlanned != null && vRest != null)
              Text(
                vRest >= 0
                    ? vTexts.siteBudgetLeft(vMoney.format(vPlanned), vMoney.format(vRest))
                    : vTexts.siteBudgetOver(vMoney.format(vPlanned), vMoney.format(-vRest)),
                key: const Key('budget-planned'),
                style: vRest < 0 ? TextStyle(color: Theme.of(pContext).colorScheme.error) : null,
              ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  key: const Key('budget-add'),
                  onPressed: () => _add(pContext),
                  child: ActionLabel(Icons.add, vTexts.siteBudgetAdd),
                ),
                OutlinedButton(
                  key: const Key('budget-plan'),
                  onPressed: () => _plan(pContext),
                  child: ActionLabel(Icons.check, vTexts.siteBudgetPlannedSet),
                ),
                if (saveFile != null && controller.items.isNotEmpty)
                  OutlinedButton(
                    key: const Key('budget-csv'),
                    onPressed: () => _export(pContext),
                    child: ActionLabel(Icons.upload, vTexts.siteBudgetCsv),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}
