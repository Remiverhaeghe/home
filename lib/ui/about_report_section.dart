import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/error_log.dart';
import '../logic/probes.dart';
import '../logic/problem_report.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import '../storage/error_log_store.dart';
import '../storage/probe_store.dart';

/// Rapport de problème : rassemble version, réglages, santé du relevé, erreurs et journal détaillé
/// dans un seul fichier à enregistrer et à joindre à un signalement.
class AboutReportSection extends StatelessWidget {
  const AboutReportSection({
    super.key,
    required this.files,
    required this.log,
    required this.saveFile,
    this.detail,
    this.probes,
    this.clock = DateTime.now,
  });

  final BackgroundFiles files;
  final ErrorLogStore log;
  final DetailLog? detail;
  final ProbeStore? probes;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;
  final DateTime Function() clock;

  Future<void> _save(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vReport = buildProblemReport(
      pNow: clock(),
      pVersion: appVersionFull,
      pHealth: await files.loadHealth(),
      pReadMinutes: await files.readIntervalMinutes(),
      pQuiet: await files.quietHours(),
      pSummaryOn: await files.summaryEnabled(),
      pFollowed: (await files.loadFollowed()).length,
      pErrors: await log.read(),
      pDetail: await detail?.read() ?? '',
      pProbes: await probes?.load() ?? const ProbeLog(),
    );
    if (await saveFile('home-rapport.txt', Uint8List.fromList(utf8.encode(vReport)))) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.reportSaved)));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vTexts.reportTitle, style: Theme.of(pContext).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(vTexts.reportHint),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const Key('report-save'),
          onPressed: () => _save(pContext),
          icon: const Icon(Icons.description_outlined),
          label: Text(vTexts.reportSave),
        ),
      ],
    );
  }
}
