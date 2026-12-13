import 'package:flutter/material.dart';

import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/tp357s.dart';
import '../state/history_fetch.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';
import 'action_label.dart';

/// Récupère l'historique de tous les TP357S trouvés, l'un après l'autre (un seul accès Bluetooth à
/// la fois), et donne un bilan par capteur.
class HistoryFetchAllSection extends StatefulWidget {
  const HistoryFetchAllSection({
    super.key,
    required this.link,
    required this.devices,
    required this.controller,
    this.files,
    this.clock = DateTime.now,
  });

  final Tp357Link link;
  final List<Tp357Device> devices;
  final SensorsController controller;
  final BackgroundFiles? files;
  final DateTime Function() clock;

  @override
  State<HistoryFetchAllSection> createState() => _HistoryFetchAllSectionState();
}

class _HistoryFetchAllSectionState extends State<HistoryFetchAllSection> {
  bool _running = false;
  bool _disposed = false;
  int _rank = 0;
  final _results = <String, HistoryFetchResult>{};

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  List<Tp357Device> get _sensors => [
    for (final vDevice in widget.devices)
      if (isTp357sName(vDevice.name)) vDevice,
  ];

  Future<void> _start() async {
    final vSensors = _sensors;
    setState(() {
      _running = true;
      _results.clear();
    });
    for (var vIndex = 0; vIndex < vSensors.length && !_disposed; vIndex++) {
      setState(() => _rank = vIndex + 1);
      final vResult = await fetchHistory(
        pLink: widget.link,
        pDevice: vSensors[vIndex],
        pController: widget.controller,
        pAt: widget.clock(),
        pFiles: widget.files,
        pCancelled: () => _disposed,
      );
      if (_disposed) {
        return;
      }
      setState(() => _results[vSensors[vIndex].name] = vResult);
    }
    if (!_disposed) {
      setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vSensors = _sensors;
    if (vSensors.length < 2) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton(
          key: const Key('history-fetch-all'),
          onPressed: _running ? null : _start,
          child: ActionLabel(Icons.download, vTexts.historyFetchAll(vSensors.length)),
        ),
        if (_running) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(key: Key('history-fetch-all-progress')),
          const SizedBox(height: 4),
          Text(
            vTexts.historyFetchAllRunning(_rank, vSensors.length, vSensors[_rank - 1].name),
            key: const Key('history-fetch-all-status'),
          ),
        ],
        for (final vEntry in _results.entries)
          Text(
            vEntry.value.completed
                ? vTexts.historyFetchAllLine(vEntry.key, vEntry.value.imported)
                : vTexts.historyFetchAllFailed(vEntry.key),
            key: Key('history-fetch-all-${vEntry.key}'),
          ),
      ],
    );
  }
}
