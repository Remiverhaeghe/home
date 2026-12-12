import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/history_fill.dart';
import '../state/history_fetch.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';

/// Écart moyen de température à partir duquel on le signale (en °C) : en dessous, c'est la
/// précision ordinaire des capteurs.
const historyGapNotice = 0.3;

/// Un seul bouton pour récupérer l'historique d'un TP357S : relève les trames, les décode et les
/// ajoute aux relevés dès que le capteur a fini, puis dit combien de trous il a comblés.
class HistoryFetchSection extends StatefulWidget {
  const HistoryFetchSection({
    super.key,
    required this.link,
    required this.device,
    required this.controller,
    this.files,
    this.clock = DateTime.now,
  });

  final Tp357Link link;
  final Tp357Device device;
  final SensorsController controller;

  /// Pour signaler au service d'arrière-plan que le Bluetooth est pris.
  final BackgroundFiles? files;
  final DateTime Function() clock;

  @override
  State<HistoryFetchSection> createState() => _HistoryFetchSectionState();
}

class _HistoryFetchSectionState extends State<HistoryFetchSection> {
  bool _running = false;
  bool _failed = false;
  bool _disposed = false;
  int _frames = 0;
  HistoryFetchResult? _result;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _running = true;
      _failed = false;
      _frames = 0;
      _result = null;
    });
    final vResult = await fetchHistory(
      pLink: widget.link,
      pDevice: widget.device,
      pController: widget.controller,
      pAt: widget.clock(),
      pFiles: widget.files,
      pOnFrames: (pFrames) {
        if (!_disposed) {
          setState(() => _frames = pFrames);
        }
      },
      pCancelled: () => _disposed,
    );
    if (_disposed) {
      return;
    }
    setState(() {
      _running = false;
      _failed = !vResult.completed;
      _result = vResult.completed ? vResult : null;
    });
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vResult = _result;
    final vGap = vResult?.gap;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton(
          key: const Key('history-fetch'),
          onPressed: _running ? null : _start,
          child: Text(vTexts.historyFetchButton),
        ),
        if (_running) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(key: Key('history-fetch-progress')),
          const SizedBox(height: 4),
          Text(vTexts.historyFetchRunning(_frames), key: const Key('history-fetch-status')),
        ],
        if (_failed)
          Text(
            vTexts.historyFetchFailed,
            key: const Key('history-fetch-status'),
            style: TextStyle(color: vTheme.colorScheme.error),
          ),
        if (vResult != null)
          Text(
            vResult.imported == 0
                ? vTexts.historyFetchEmpty
                : vTexts.historyFetchDone(
                    vResult.imported,
                    vResult.fill.gaps,
                    vResult.fill.filled,
                  ),
            key: const Key('history-fetch-status'),
          ),
        if (vGap != null && vGap >= historyGapNotice)
          Text(
            vTexts.historyFetchGap(NumberFormat('0.0').format(vGap)),
            key: const Key('history-fetch-gap'),
            style: vTheme.textTheme.bodySmall,
          ),
      ],
    );
  }
}
