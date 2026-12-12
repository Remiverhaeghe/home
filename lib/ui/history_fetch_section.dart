import 'dart:async';

import 'package:flutter/material.dart';

import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/history_fill.dart';
import '../logic/reading.dart';
import '../logic/tp357s.dart';
import '../logic/tp357s_history.dart';
import '../state/sensors_controller.dart';

/// Un seul bouton pour récupérer l'historique d'un TP357S : relève les trames, les décode et les
/// ajoute aux relevés dès que le capteur a fini, puis dit combien de trous il a comblés.
class HistoryFetchSection extends StatefulWidget {
  const HistoryFetchSection({
    super.key,
    required this.link,
    required this.device,
    required this.controller,
    this.clock = DateTime.now,
  });

  final Tp357Link link;
  final Tp357Device device;
  final SensorsController controller;
  final DateTime Function() clock;

  @override
  State<HistoryFetchSection> createState() => _HistoryFetchSectionState();
}

class _HistoryFetchSectionState extends State<HistoryFetchSection> {
  StreamSubscription<String>? _subscription;
  final _lines = <String>[];
  bool _running = false;
  bool _failed = false;
  HistoryFill? _fill;
  int _imported = 0;

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  int get _frames => _lines.where((pLine) => pLine.startsWith('notification')).length;

  void _start() {
    final vAt = widget.clock();
    unawaited(_subscription?.cancel());
    setState(() {
      _lines.clear();
      _running = true;
      _failed = false;
      _fill = null;
      _imported = 0;
    });
    _subscription = widget.link
        .probeHistory(widget.device.id, vAt, tp357sWindows)
        .listen(
          (pLine) {
            setState(() => _lines.add(pLine));
            if (pLine.startsWith('relevé terminé')) {
              unawaited(_finish(vAt));
            } else if (pLine.startsWith('relevé interrompu')) {
              setState(() {
                _running = false;
                _failed = true;
              });
            }
          },
          onError: (Object _) => setState(() {
            _running = false;
            _failed = true;
          }),
        );
  }

  /// Décode ce qui a été reçu, mesure ce que l'historique comble, puis l'ajoute aux relevés.
  Future<void> _finish(DateTime pAt) async {
    final vHistory = readingsFromProbe(_lines, tp357sWindows, pAt);
    final vOwn = <Reading>[
      for (final vSensor in widget.controller.sensors)
        if (vSensor.name == widget.device.name) ...vSensor.readings,
    ];
    final vFill = historyFill(vOwn, vHistory);
    final vCount = vHistory.isEmpty
        ? 0
        : await widget.controller.importReadings(widget.device.name, vHistory);
    if (!mounted) {
      return;
    }
    setState(() {
      _running = false;
      _fill = vFill;
      _imported = vCount;
    });
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vFill = _fill;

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
        if (vFill != null)
          Text(
            _imported == 0
                ? vTexts.historyFetchEmpty
                : vTexts.historyFetchDone(_imported, vFill.gaps, vFill.filled),
            key: const Key('history-fetch-status'),
          ),
      ],
    );
  }
}
