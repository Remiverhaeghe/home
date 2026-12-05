import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/error_log.dart';
import '../logic/atelier_link.dart';
import '../logic/pc_bridge.dart';
import '../logic/pc_pack.dart';
import '../logic/probes.dart';
import '../logic/problem_report.dart';
import '../net/pc_link.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import '../storage/error_log_store.dart';
import '../storage/house_store.dart';
import '../storage/pc_bridge_store.dart';
import '../storage/pc_pack_files.dart';
import '../storage/probe_store.dart';
import 'pc_bridge_dialog.dart';

/// Rapport de problème : rassemble version, réglages, santé du relevé, erreurs et journal détaillé
/// dans un seul fichier à enregistrer et à joindre à un signalement.
class AboutReportSection extends StatefulWidget {
  const AboutReportSection({
    super.key,
    required this.files,
    required this.log,
    required this.saveFile,
    this.detail,
    this.probes,
    this.bridge,
    this.link,
    this.clock = DateTime.now,
  });

  final BackgroundFiles files;
  final ErrorLogStore log;
  final DetailLog? detail;
  final ProbeStore? probes;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;
  final DateTime Function() clock;

  /// Pont vers l'ordinateur (réglage) et dépôt ; par défaut le fichier privé et le réseau de la
  /// maison, remplacés dans les tests.
  final PcBridgeStore? bridge;
  final PcLink? link;

  @override
  State<AboutReportSection> createState() => _AboutReportSectionState();
}

class _AboutReportSectionState extends State<AboutReportSection> {
  late final PcBridgeStore _bridge =
      widget.bridge ?? FilePcBridgeStore(File('${widget.files.folder.path}/pont-pc.json'));
  late final PcLink _link = widget.link ?? HttpPcLink(detail: widget.detail);

  Future<String> _report() async => buildProblemReport(
    pNow: widget.clock(),
    pVersion: appVersionFull,
    pHealth: await widget.files.loadHealth(),
    pReadMinutes: await widget.files.readIntervalMinutes(),
    pQuiet: await widget.files.quietHours(),
    pSummaryOn: await widget.files.summaryEnabled(),
    pFollowed: (await widget.files.loadFollowed()).length,
    pErrors: await widget.log.read(),
    pDetail: await widget.detail?.read() ?? '',
    pProbes: await widget.probes?.load() ?? const ProbeLog(),
  );

  Future<void> _save(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vReport = await _report();
    if (await widget.saveFile('home-rapport.txt', Uint8List.fromList(utf8.encode(vReport)))) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.reportSaved)));
    }
  }

  Future<void> _configure() async {
    final vCurrent = await _bridge.load();
    if (!mounted) {
      return;
    }
    final vNew = await askPcBridge(context, vCurrent);
    if (vNew != null) {
      await _bridge.save(vNew);
    }
  }

  /// Pont prêt à servir : celui du réglage, ou celui que l'on saisit à l'instant. Null si on renonce.
  Future<PcBridge?> _readyBridge() async {
    final vBridge = await _bridge.load();
    if (vBridge.isValid) {
      return vBridge;
    }
    if (!mounted) {
      return null;
    }
    final vNew = await askPcBridge(context, vBridge);
    if (vNew == null) {
      return null;
    }
    await _bridge.save(vNew);

    return vNew;
  }

  Future<void> _sendToPc() async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vBridge = await _readyBridge();
    if (vBridge == null) {
      return;
    }
    final vBytes = utf8.encode(await _report());
    try {
      await _link.send(vBridge, bridgeFileName(widget.clock()), vBytes);
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.pcBridgeSent)));
    } on PcLinkException catch (pError) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.pcBridgeFailed(pError.reason))));
    }
  }

  /// Rapport, sauvegarde, dimensions des pièces et tous les journaux, d'un seul geste. Le dépôt
  /// s'arrête au premier refus : inutile d'insister si le PC ne répond pas.
  Future<void> _sendAll() async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vBridge = await _readyBridge();
    if (vBridge == null) {
      return;
    }
    final vNow = widget.clock();
    final vFolder = widget.files.folder;
    final vHouse = await FileHouseStore(File('${vFolder.path}/maison.json')).load();
    final vPack = buildPack(
      pNow: vNow,
      pReportName: bridgeFileName(vNow),
      pReport: await _report(),
      pData: await readPackData(vFolder),
      pLogs: await readPackLogs(vFolder),
      pRooms: atelierRooms(vHouse).isEmpty ? '' : atelierRoomsJson(vHouse),
    );
    var vDone = 0;
    try {
      for (final vFile in vPack) {
        await _link.send(vBridge, vFile.name, utf8.encode(vFile.text));
        vDone++;
      }
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.pcBridgeAllSent(vDone))));
    } on PcLinkException catch (pError) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.pcBridgeFailed(pError.reason))));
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
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              key: const Key('report-save'),
              onPressed: () => _save(pContext),
              icon: const Icon(Icons.description_outlined),
              label: Text(vTexts.reportSave),
            ),
            FilledButton.tonalIcon(
              key: const Key('report-send-pc'),
              onPressed: _sendToPc,
              icon: const Icon(Icons.computer_outlined),
              label: Text(vTexts.pcBridgeSend),
            ),
            FilledButton.tonalIcon(
              key: const Key('report-send-all-pc'),
              onPressed: _sendAll,
              icon: const Icon(Icons.drive_folder_upload_outlined),
              label: Text(vTexts.pcBridgeSendAll),
            ),
            TextButton(
              key: const Key('report-pc-settings'),
              onPressed: _configure,
              child: Text(vTexts.pcBridgeSettings),
            ),
          ],
        ),
      ],
    );
  }
}
