import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/history_capture.dart';
import '../logic/reading.dart';
import '../logic/pc_pack.dart';
import '../logic/tp357.dart';
import '../logic/tp357s.dart';
import '../logic/tp357s_history.dart';
import '../state/sensors_controller.dart';
import '../net/pc_link.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import '../storage/pc_bridge_store.dart';
import 'action_label.dart';
import 'pc_bridge_access.dart';
import 'expandable_text.dart';

/// Trames brutes de l'historique d'un capteur, pour vérifier le décodage avec l'appli du fabricant.
class DiagnosticScreen extends StatefulWidget {
  const DiagnosticScreen({
    super.key,
    required this.link,
    required this.device,
    this.detail,
    this.files,
    this.bridge,
    this.pcLink,
    this.controller,
    this.clock = DateTime.now,
  });

  final Tp357Link link;
  final Tp357Device device;

  /// Journal détaillé : reçoit un résumé de chaque demande d'historique.
  final DetailLog? detail;

  /// Dossier de l'appli, où vit le réglage du pont vers le PC ; sans lui (ni [bridge]), le bouton
  /// d'envoi n'apparaît pas.
  final BackgroundFiles? files;
  final PcBridgeStore? bridge;
  final PcLink? pcLink;

  /// Relevés de l'appli : sans lui, l'historique relevé d'un TP357S ne peut pas y être ajouté.
  final SensorsController? controller;
  final DateTime Function() clock;

  @override
  State<DiagnosticScreen> createState() => _DiagnosticScreenState();
}

class _DiagnosticScreenState extends State<DiagnosticScreen> {
  /// Au-delà, les trames suivantes ne sont plus affichées (elles restent comptées).
  static const _maxShown = 300;

  /// Trames gardées pour le résumé du journal (un an d'historique en compte plusieurs milliers).
  static const _maxKept = 20000;

  final _lines = <String>[];
  final _all = <List<int>>[];
  final _watch = Stopwatch();
  var _count = 0;
  var _period = HistoryPeriod.day;
  StreamSubscription<List<int>>? _frames;
  StreamSubscription<String>? _probing;
  // État du relevé en cours : actif, fini normalement, ou interrompu
  bool _probeRunning = false;
  bool _probeInterrupted = false;
  final _probeLines = <String>[];
  DateTime? _historyAt;
  bool _failed = false;

  PcBridgeStore? get _bridgeStore =>
      widget.bridge ??
      (widget.files == null
          ? null
          : FilePcBridgeStore(File('${widget.files!.folder.path}/pont-pc.json')));

  @override
  void dispose() {
    unawaited(_frames?.cancel());
    unawaited(_probing?.cancel());
    unawaited(widget.files?.clearBluetoothBusy());
    super.dispose();
  }

  void _ask() {
    unawaited(_frames?.cancel());
    setState(() {
      _lines.clear();
      _all.clear();
      _count = 0;
      _failed = false;
    });
    _watch
      ..reset()
      ..start();
    unawaited(widget.detail?.note('historique', 'demande ${_period.name} envoyée au capteur'));
    _frames = widget.link.rawHistory(widget.device.id, _period).listen((pFrame) {
      setState(() {
        _count++;
        if (_all.length < _maxKept) {
          _all.add(pFrame);
        }
        if (_lines.length < _maxShown) {
          _lines.add(hexOf(pFrame));
        }
      });
    }, onError: (Object _) => setState(() => _failed = true));
  }

  /// Suit un relevé : les lignes s'affichent au fur et à mesure, l'état dit s'il est en cours.
  void _follow(Stream<String> pLines) {
    unawaited(_probing?.cancel());
    setState(() {
      _probeLines.clear();
      _probeRunning = true;
      _probeInterrupted = false;
    });
    _probing = pLines.listen(
      (pLine) {
        setState(() {
          _probeLines.add(pLine);
          if (pLine.startsWith('relevé terminé')) _probeRunning = false;
          if (pLine.startsWith('relevé interrompu')) {
            _probeRunning = false;
            _probeInterrupted = true;
          }
        });
        // Le service d'arrière-plan saute ses tours tant qu'un relevé se sert du Bluetooth
        unawaited(
          _probeRunning
              ? widget.files?.markBluetoothBusy(DateTime.now())
              : widget.files?.clearBluetoothBusy(),
        );
      },
      onError: (Object _) => setState(() {
        _failed = true;
        _probeRunning = false;
        _probeInterrupted = true;
      }),
      onDone: () {
        unawaited(widget.files?.clearBluetoothBusy());
        if (mounted && _probeRunning) setState(() => _probeRunning = false);
      },
    );
  }

  /// Relève le protocole du capteur : droits de chaque caractéristique, puis réponses aux demandes
  /// connues.
  void _probe() {
    unawaited(widget.detail?.note('historique', 'relevé du protocole demandé'));
    _follow(widget.link.probeProtocol(widget.device.id));
  }

  /// Rejoue la séquence de l'appli du fabricant pour l'historique du TP357S, avec trois fenêtres
  /// (20 jours, 24 heures, 1 heure), pour voir ce que le capteur renvoie de plus fin.
  void _probeHistory() {
    final vAt = widget.clock();
    unawaited(widget.detail?.note('historique', 'relevé de l\'historique TP357S demandé'));
    _follow(widget.link.probeHistory(widget.device.id, vAt, tp357sWindows));
    setState(() => _historyAt = vAt);
  }

  /// Relevés décodés de l'historique reçu, vides tant que le relevé n'a pas été demandé.
  List<Reading> get _historyReadings {
    final vAt = _historyAt;

    return vAt == null ? const [] : readingsFromProbe(_probeLines, tp357sWindows, vAt);
  }

  /// Ajoute l'historique décodé aux relevés du capteur.
  Future<void> _importHistory(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vController = widget.controller;
    if (vController == null) {
      return;
    }
    final vCount = await vController.importReadings(widget.device.name, _historyReadings);
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.diagnosticImported(vCount))));
  }

  /// Nombre de trames reçues pendant le relevé.
  int get _probeFrames => _probeLines.where((pLine) => pLine.startsWith('notification')).length;

  Widget _probeStatus(AppLocalizations pTexts, ThemeData pTheme) {
    if (_probeLines.isEmpty && !_probeRunning) return const SizedBox.shrink();
    final vText = _probeRunning
        ? pTexts.diagnosticProbeRunning(_probeFrames)
        : _probeInterrupted
        ? pTexts.diagnosticProbeStopped(_probeFrames)
        : pTexts.diagnosticProbeDone(_probeFrames);
    final vColor = _probeRunning
        ? pTheme.colorScheme.primary
        : _probeInterrupted
        ? pTheme.colorScheme.error
        : pTheme.colorScheme.tertiary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_probeRunning) const LinearProgressIndicator(key: Key('diagnostic-probe-progress')),
          const SizedBox(height: 6),
          Text(
            vText,
            key: const Key('diagnostic-probe-status'),
            style: TextStyle(color: vColor, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  /// Dépose le relevé du protocole sur le PC.
  Future<void> _sendProbeToPc(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vStore = _bridgeStore;
    if (vStore == null) {
      return;
    }
    final vBridge = await readyPcBridge(pContext, vStore);
    if (vBridge == null) {
      return;
    }
    final vNow = widget.clock();
    try {
      await (widget.pcLink ?? HttpPcLink(detail: widget.detail)).send(
        vBridge,
        framesFileName('sonde', vNow),
        utf8.encode(probeDump(pDevice: widget.device.name, pLines: _probeLines, pNow: vNow)),
      );
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.pcBridgeSent)));
    } on PcLinkException catch (pError) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.pcBridgeFailed(pError.reason))));
    }
  }

  /// Écrit le résumé de la demande dans le journal détaillé.
  Future<void> _log(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    for (final vLine in historyCaptureNotes(_all, _period, _watch.elapsed)) {
      await widget.detail?.note('historique', vLine);
    }
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.diagnosticLogged)));
  }

  /// Dépose toutes les trames reçues (pas seulement les 300 affichées) sur le PC.
  Future<void> _sendToPc(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vStore = _bridgeStore;
    if (vStore == null) {
      return;
    }
    final vBridge = await readyPcBridge(pContext, vStore);
    if (vBridge == null) {
      return;
    }
    final vNow = widget.clock();
    final vText = framesDump(
      pDevice: widget.device.name,
      pPeriod: _period.name,
      pFrames: _all,
      pNow: vNow,
    );
    try {
      await (widget.pcLink ?? HttpPcLink(detail: widget.detail)).send(
        vBridge,
        framesFileName(_period.name, vNow),
        utf8.encode(vText),
      );
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.pcBridgeSent)));
    } on PcLinkException catch (pError) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.pcBridgeFailed(pError.reason))));
    }
  }

  Future<void> _copy(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    await Clipboard.setData(ClipboardData(text: _lines.join('\n')));
    if (pContext.mounted) {
      ScaffoldMessenger.of(pContext).showSnackBar(SnackBar(content: Text(vTexts.diagnosticCopied)));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.diagnosticTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ExpandableText(vTexts.diagnosticHelp),
          const SizedBox(height: 12),
          SegmentedButton<HistoryPeriod>(
            segments: [
              ButtonSegment(value: HistoryPeriod.day, label: Text(vTexts.diagnosticDay)),
              ButtonSegment(value: HistoryPeriod.week, label: Text(vTexts.diagnosticWeek)),
              ButtonSegment(value: HistoryPeriod.year, label: Text(vTexts.diagnosticYear)),
            ],
            selected: {_period},
            onSelectionChanged: (pSelected) => setState(() => _period = pSelected.first),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _ask, child: ActionLabel(Icons.search, vTexts.diagnosticAsk)),
          if (_failed) ...[
            const SizedBox(height: 12),
            Text(
              vTexts.bluetoothError,
              style: TextStyle(color: Theme.of(pContext).colorScheme.error),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('diagnostic-probe'),
            onPressed: _probeRunning ? null : _probe,
            child: ActionLabel(Icons.search, vTexts.diagnosticProbe),
          ),
          OutlinedButton(
            key: const Key('diagnostic-probe-history'),
            onPressed: _probeRunning ? null : _probeHistory,
            child: ActionLabel(Icons.search, vTexts.diagnosticProbeHistory),
          ),
          _probeStatus(vTexts, Theme.of(pContext)),
          if (widget.controller != null && !_probeRunning && _historyReadings.isNotEmpty)
            TextButton(
              key: const Key('diagnostic-import-history'),
              onPressed: () => _importHistory(pContext),
              child: ActionLabel(Icons.download, vTexts.diagnosticImportHistory),
            ),
          if (_probeLines.isNotEmpty && _bridgeStore != null)
            TextButton(
              key: const Key('diagnostic-probe-send'),
              onPressed: () => _sendProbeToPc(pContext),
              child: ActionLabel(Icons.upload, vTexts.diagnosticProbeSend),
            ),
          for (final vLine in _probeLines)
            Text(vLine, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
          const SizedBox(height: 12),
          Text(vTexts.diagnosticCount(_count)),
          if (_lines.isNotEmpty)
            TextButton(
              onPressed: () => _copy(pContext),
              child: ActionLabel(Icons.copy, vTexts.diagnosticCopy),
            ),
          if (_lines.isNotEmpty && _bridgeStore != null)
            TextButton(
              key: const Key('diagnostic-send-pc'),
              onPressed: () => _sendToPc(pContext),
              child: ActionLabel(Icons.upload, vTexts.diagnosticSendPc),
            ),
          if (_lines.isNotEmpty && widget.detail != null)
            TextButton(
              key: const Key('diagnostic-log'),
              onPressed: () => _log(pContext),
              child: ActionLabel(Icons.article_outlined, vTexts.diagnosticLog),
            ),
          for (final vLine in _lines)
            Text(vLine, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
        ],
      ),
    );
  }
}
