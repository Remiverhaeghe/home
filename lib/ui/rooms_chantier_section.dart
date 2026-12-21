import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/chantier_exchange.dart';
import '../state/ac_controller.dart';
import '../state/site_budget_controller.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'expandable_text.dart';

/// Échange des dépenses de chantier avec Atelier : Atelier garde le budget global et les tickets,
/// Home les achats faits pour une pièce. Chaque côté reprend l'autre sans doubler.
class RoomsChantierSection extends StatelessWidget {
  const RoomsChantierSection({
    super.key,
    required this.budget,
    required this.saveFile,
    required this.pickFile,
    this.clock = DateTime.now,
    this.ac,
  });

  final SiteBudgetController budget;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;
  final Future<String?> Function() pickFile;
  final DateTime Function() clock;

  /// Heures de marche et coût des clims, pour joindre le chauffage du dernier mois à l'export.
  final AcController? ac;

  Future<void> _export(BuildContext pContext) async {
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vSaved = AppLocalizations.of(pContext).atelierSaved;
    final vTexts = AppLocalizations.of(pContext);
    final vNow = clock();
    final vHeating = ac == null ? null : lastHeatingMonth(ac!.runs, ac!.reportUnits, vNow);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vBytes = Uint8List.fromList(
      utf8.encode(
        chantierExportJson(
          budget.data,
          vNow,
          pHeating: vHeating,
          pHeatingLabel: vHeating == null
              ? ''
              : vTexts.atelierHeatingLabel(
                  DateFormat.yMMMM(vLocale).format(vHeating.month),
                  vHeating.hours.round().toString(),
                ),
          pHeatingRoom: vTexts.atelierHeatingRoom,
        ),
      ),
    );
    if (await saveFile('home-chantier.json', vBytes)) {
      vMessenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(vSaved)));
    }
  }

  Future<void> _import(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vText = await pickFile();
    if (vText == null) {
      return;
    }
    final vAdded = await budget.importExchange(vText);
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(
      SnackBar(
        content: Text(
          vAdded == null ? vTexts.atelierBudgetBad : vTexts.atelierBudgetImported(vAdded),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardTitle(icon: Icons.euro, text: vTexts.atelierBudgetTitle),
          ExpandableText(vTexts.atelierBudgetHint, style: vTheme.bodySmall),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                key: const Key('atelier-budget-export'),
                onPressed: () => _export(pContext),
                child: ActionLabel(Icons.upload, vTexts.atelierBudgetExport),
              ),
              OutlinedButton(
                key: const Key('atelier-budget-import'),
                onPressed: () => _import(pContext),
                child: ActionLabel(Icons.download, vTexts.atelierBudgetImport),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
