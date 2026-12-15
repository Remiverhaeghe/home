import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/history_schedule.dart';
import '../storage/background_files.dart';
import 'dashboard_title.dart';

/// État de la récupération planifiée de l'historique : dernière réussite, essais du jour et
/// capteurs déjà relus. Rien quand elle n'est pas activée.
class HistoryTriesSection extends StatefulWidget {
  const HistoryTriesSection({super.key, required this.files, this.clock = DateTime.now});

  final BackgroundFiles files;
  final DateTime Function() clock;

  @override
  State<HistoryTriesSection> createState() => _HistoryTriesSectionState();
}

typedef _State = ({DateTime? done, int tries, Set<String> sensors});

class _HistoryTriesSectionState extends State<HistoryTriesSection> {
  late final Future<_State?> _state = _load();

  Future<_State?> _load() async {
    if (!await widget.files.historyEnabled()) {
      return null;
    }
    final vNow = widget.clock();

    return (
      done: await widget.files.lastHistoryDone(),
      tries: await widget.files.historyTriesToday(vNow),
      sensors: await widget.files.historyDoneSensors(vNow),
    );
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vMaterial = MaterialLocalizations.of(pContext);

    return FutureBuilder<_State?>(
      future: _state,
      builder: (pContext, pSnapshot) {
        final vState = pSnapshot.data;
        if (vState == null) {
          return const SizedBox.shrink();
        }
        final vDone = vState.done;

        return Card(
          key: const Key('history-tries-section'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DashboardTitle(icon: Icons.download, text: vTexts.historyStateTitle),
                const SizedBox(height: 4),
                Text(
                  vDone == null
                      ? vTexts.historyStateNever
                      : vTexts.historyStateDone(
                          vMaterial.formatShortDate(vDone),
                          vMaterial.formatTimeOfDay(TimeOfDay.fromDateTime(vDone)),
                        ),
                ),
                Text(vTexts.historyStateTries(vState.tries, historyMaxTries)),
                if (vState.sensors.isNotEmpty)
                  Text(vTexts.historyStateSensors(vState.sensors.join(', '))),
              ],
            ),
          ),
        );
      },
    );
  }
}
