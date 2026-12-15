import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/moved_sensors.dart';
import '../logic/reading.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Capteurs dont les deux derniers jours ne ressemblent plus aux deux semaines d'avant : peut-être
/// déplacés dans une autre pièce. Un indice, que le texte dit.
class MovedSensorsSection extends StatelessWidget {
  const MovedSensorsSection({super.key, required this.sensors, required this.now});

  final List<Sensor> sensors;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vMoved = movedSensors(sensors, now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: Icons.open_with, text: vTexts.movedTitle),
        const SizedBox(height: 8),
        if (vMoved.isEmpty)
          Text(vTexts.movedNone, key: const Key('moved-none'))
        else ...[
          Text(vTexts.movedHint),
          const SizedBox(height: 8),
          for (final vItem in vMoved)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                vTexts.movedLine(
                  vItem.sensor.title,
                  vUnits.delta(vItem.tempGap),
                  vItem.humidityGap.round().toString(),
                ),
                key: Key('moved-${vItem.sensor.name}'),
              ),
            ),
        ],
      ],
    );
  }
}
