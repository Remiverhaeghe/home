import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/reports.dart';
import '../storage/background_files.dart';

/// Interrupteurs du bilan du soir (avec son heure) et du rapport du lundi.
class ReportsSection extends StatefulWidget {
  const ReportsSection({super.key, required this.files});

  final BackgroundFiles files;

  @override
  State<ReportsSection> createState() => _ReportsSectionState();
}

class _ReportsSectionState extends State<ReportsSection> {
  late Future<(bool, int, bool)> _state = _load();

  Future<(bool, int, bool)> _load() async => (
    await widget.files.eveningEnabled(),
    await widget.files.eveningStartHour(),
    await widget.files.weeklyEnabled(),
  );

  void _reload() {
    setState(() {
      _state = _load();
    });
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<(bool, int, bool)>(
      future: _state,
      builder: (pContext, pSnapshot) {
        final vEvening = pSnapshot.data?.$1 ?? false;
        final vHour = pSnapshot.data?.$2 ?? eveningHour;
        final vWeekly = pSnapshot.data?.$3 ?? false;

        return Column(
          children: [
            SwitchListTile(
              key: const Key('evening-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(vTexts.planEveningTitle),
              subtitle: Text(vTexts.planEveningHint),
              value: vEvening,
              onChanged: (pOn) async {
                await widget.files.setEveningEnabled(pOn: pOn);
                if (mounted) {
                  _reload();
                }
              },
            ),
            if (vEvening)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(vTexts.planEveningHour),
                trailing: DropdownButton<int>(
                  key: const Key('evening-hour'),
                  value: eveningHourChoices.contains(vHour) ? vHour : null,
                  items: [
                    for (final vChoice in eveningHourChoices)
                      DropdownMenuItem(
                        value: vChoice,
                        child: Text(vTexts.planSummaryHourValue(vChoice)),
                      ),
                  ],
                  onChanged: (pChoice) async {
                    if (pChoice == null) {
                      return;
                    }
                    await widget.files.setEveningStartHour(pChoice);
                    if (mounted) {
                      _reload();
                    }
                  },
                ),
              ),
            SwitchListTile(
              key: const Key('weekly-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(vTexts.planWeeklyTitle),
              subtitle: Text(vTexts.planWeeklyHint),
              value: vWeekly,
              onChanged: (pOn) async {
                await widget.files.setWeeklyEnabled(pOn: pOn);
                if (mounted) {
                  _reload();
                }
              },
            ),
          ],
        );
      },
    );
  }
}
