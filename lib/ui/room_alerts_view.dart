import 'package:flutter/material.dart';

import '../logic/alerts.dart';
import 'units_scope.dart';

/// Couleur d'une alerte selon sa gravité : rouge pour le critique, accent pour ce qui demande une
/// action, gris pour ce qui informe.
Color alertColor(BuildContext pContext, SensorAlert pAlert) {
  final vScheme = Theme.of(pContext).colorScheme;

  return switch (alertLevel(pAlert.kind)) {
    AlertLevel.critical => vScheme.error,
    AlertLevel.important => vScheme.tertiary,
    AlertLevel.info => vScheme.outline,
  };
}

/// Alertes d'une pièce, une ligne chacune sous une pastille de couleur ; rien sans alerte.
class RoomAlertList extends StatelessWidget {
  const RoomAlertList({super.key, required this.alerts});

  final List<SensorAlert> alerts;

  @override
  Widget build(BuildContext pContext) {
    if (alerts.isEmpty) {
      return const SizedBox.shrink();
    }
    final vUnits = UnitsScope.of(pContext);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final vAlert in alerts)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              children: [
                Icon(Icons.circle, size: 10, color: alertColor(pContext, vAlert)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    alertSummary([vAlert], pUnits: vUnits),
                    key: Key('room-alert-${vAlert.key}'),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
