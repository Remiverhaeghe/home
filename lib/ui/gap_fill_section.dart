import 'package:flutter/material.dart';

import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/reading_gaps.dart';
import '../logic/tp357s.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';
import 'dashboard_title.dart';
import 'history_fetch_all_section.dart';
import 'history_fetch_section.dart';

/// Jours regardés pour dire qu'un capteur a un trou à combler.
const gapFillDays = 14;

/// Propose de combler les trous avec l'historique du capteur, pour les TP357S suivis dont les
/// relevés en ont un récemment ; ne montre rien quand il n'y a rien à combler.
class GapFillSection extends StatefulWidget {
  const GapFillSection({
    super.key,
    required this.files,
    required this.link,
    required this.controller,
    this.clock = DateTime.now,
  });

  final BackgroundFiles files;
  final Tp357Link link;
  final SensorsController controller;
  final DateTime Function() clock;

  @override
  State<GapFillSection> createState() => _GapFillSectionState();
}

class _GapFillSectionState extends State<GapFillSection> {
  late final Future<List<Tp357Device>> _devices = _load();

  Future<List<Tp357Device>> _load() async {
    final vSince = widget.clock().subtract(const Duration(days: gapFillDays));
    final vFollowed = await widget.files.loadFollowed();

    return [
      for (final vDevice in vFollowed)
        if (isTp357sName(vDevice.name) && _hasGap(vDevice.name, vSince))
          (id: vDevice.id, name: vDevice.name),
    ];
  }

  bool _hasGap(String pName, DateTime pSince) {
    for (final vSensor in widget.controller.sensors) {
      if (vSensor.name == pName) {
        return readingGaps(vSensor.readings).any((pGap) => !pGap.end.isBefore(pSince));
      }
    }

    return false;
  }

  @override
  Widget build(BuildContext pContext) {
    return FutureBuilder<List<Tp357Device>>(
      future: _devices,
      builder: (pContext, pSnapshot) {
        final vDevices = pSnapshot.data ?? const <Tp357Device>[];
        if (vDevices.isEmpty) {
          return const SizedBox.shrink();
        }
        final vTexts = AppLocalizations.of(pContext);

        return Card(
          key: const Key('gap-fill'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DashboardTitle(icon: Icons.auto_fix_high, text: vTexts.gapFillTitle),
                const SizedBox(height: 4),
                Text(vTexts.gapFillHint(vDevices.length)),
                const SizedBox(height: 8),
                if (vDevices.length == 1)
                  HistoryFetchSection(
                    link: widget.link,
                    device: vDevices.single,
                    controller: widget.controller,
                    files: widget.files,
                  )
                else
                  HistoryFetchAllSection(
                    link: widget.link,
                    devices: vDevices,
                    controller: widget.controller,
                    files: widget.files,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
