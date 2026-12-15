import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/open_window.dart';
import '../logic/reading.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Pièces dont la température a chuté vite puis est restée basse : une fenêtre peut-être restée
/// ouverte. Un soupçon que le texte dit comme tel.
class OpenWindowsSection extends StatelessWidget {
  const OpenWindowsSection({super.key, required this.sensors, required this.now});

  final List<Sensor> sensors;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vTime = DateFormat.Hm(Localizations.localeOf(pContext).toString());
    final vLines = <Widget>[];
    for (final vSensor in sensors) {
      for (final vFound in openWindows(vSensor.readings, now)) {
        final vArgs = (vUnits.delta(-vFound.drop), vTime.format(vFound.since));
        vLines.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              vFound.ongoing
                  ? vTexts.openWindowsOngoing(vSensor.title, vArgs.$1, vArgs.$2, vFound.minutes)
                  : vTexts.openWindowsDone(vSensor.title, vArgs.$1, vArgs.$2, vFound.minutes),
              key: Key('open-${vSensor.name}-${vFound.since.millisecondsSinceEpoch}'),
            ),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: Icons.window, text: vTexts.openWindowsTitle),
        const SizedBox(height: 8),
        if (vLines.isEmpty)
          Text(vTexts.openWindowsNone, key: const Key('open-none'))
        else ...[
          Text(vTexts.openWindowsHint),
          const SizedBox(height: 8),
          ...vLines,
        ],
      ],
    );
  }
}
