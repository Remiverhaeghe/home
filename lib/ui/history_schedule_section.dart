import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/history_schedule.dart';
import '../storage/background_files.dart';

/// Interrupteur de la récupération de l'historique chaque soir (avec son heure) par le service
/// d'arrière-plan.
class HistoryScheduleSection extends StatefulWidget {
  const HistoryScheduleSection({super.key, required this.files});

  final BackgroundFiles files;

  @override
  State<HistoryScheduleSection> createState() => _HistoryScheduleSectionState();
}

class _HistoryScheduleSectionState extends State<HistoryScheduleSection> {
  late Future<(bool, int)> _state = _load();

  Future<(bool, int)> _load() async =>
      (await widget.files.historyEnabled(), await widget.files.historyStartHour());

  void _reload() {
    setState(() {
      _state = _load();
    });
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<(bool, int)>(
      future: _state,
      builder: (pContext, pSnapshot) {
        final vOn = pSnapshot.data?.$1 ?? false;
        final vHour = pSnapshot.data?.$2 ?? historyDefaultHour;

        return Column(
          children: [
            SwitchListTile(
              key: const Key('history-schedule-switch'),
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.history),
              title: Text(vTexts.planHistoryTitle),
              subtitle: Text(vTexts.planHistoryHint),
              value: vOn,
              onChanged: (pOn) async {
                await widget.files.setHistoryEnabled(pOn: pOn);
                if (mounted) {
                  _reload();
                }
              },
            ),
            if (vOn)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(vTexts.planHistoryHour),
                trailing: DropdownButton<int>(
                  key: const Key('history-schedule-hour'),
                  value: historyHourChoices.contains(vHour) ? vHour : null,
                  items: [
                    for (final vChoice in historyHourChoices)
                      DropdownMenuItem(
                        value: vChoice,
                        child: Text(vTexts.planSummaryHourValue(vChoice)),
                      ),
                  ],
                  onChanged: (pChoice) async {
                    if (pChoice == null) {
                      return;
                    }
                    await widget.files.setHistoryStartHour(pChoice);
                    if (mounted) {
                      _reload();
                    }
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
