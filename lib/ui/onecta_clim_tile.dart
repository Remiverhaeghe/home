import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/onecta.dart';
import '../state/onecta_controller.dart';

String _degrees(double pValue) =>
    pValue == pValue.roundToDouble() ? pValue.toStringAsFixed(0) : pValue.toStringAsFixed(1);

String onectaModeLabel(AppLocalizations pTexts, OnectaMode pMode) => switch (pMode) {
  OnectaMode.auto => pTexts.onectaModeAuto,
  OnectaMode.dry => pTexts.onectaModeDry,
  OnectaMode.cooling => pTexts.onectaModeCooling,
  OnectaMode.heating => pTexts.onectaModeHeating,
  OnectaMode.fanOnly => pTexts.onectaModeFanOnly,
};

/// Une climatisation du compte : marche, mode et consigne par pas de l'unité.
class OnectaClimTile extends StatelessWidget {
  const OnectaClimTile({super.key, required this.clim, required this.controller});

  final OnectaClim clim;
  final OnectaController controller;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vSetpoint = clim.setpoint;
    final vReadings = [
      if (clim.roomTemp != null) vTexts.onectaRoomTemp(_degrees(clim.roomTemp!)),
      if (clim.outdoorTemp != null) vTexts.onectaOutdoorTemp(_degrees(clim.outdoorTemp!)),
    ];

    return Card(
      key: Key('onecta-clim-${clim.key}'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              key: Key('onecta-power-${clim.key}'),
              contentPadding: EdgeInsets.zero,
              title: Text(clim.name),
              subtitle: Text(clim.online ? vReadings.join(' · ') : vTexts.onectaOffline),
              value: clim.on,
              onChanged: clim.online ? (pOn) => controller.setPower(clim, pOn: pOn) : null,
            ),
            if (!clim.on && clim.online)
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  key: Key('onecta-quick-${clim.key}'),
                  icon: const Icon(Icons.bolt),
                  label: Text(vTexts.onectaQuickOn(_degrees(controller.quickSetpoint))),
                  onPressed: () => controller.apply(
                    clim,
                    pOn: true,
                    pMode: switch (clim.mode) {
                      OnectaMode.cooling => OnectaMode.cooling,
                      OnectaMode.auto => OnectaMode.auto,
                      _ => OnectaMode.heating,
                    },
                    pSetpoint: controller.quickSetpoint,
                  ),
                ),
              ),
            Wrap(
              spacing: 8,
              children: [
                for (final vMode in OnectaMode.values)
                  ChoiceChip(
                    key: Key('onecta-mode-${vMode.api}-${clim.key}'),
                    label: Text(onectaModeLabel(vTexts, vMode)),
                    selected: clim.mode == vMode,
                    onSelected: clim.online && clim.mode != vMode
                        ? (_) => controller.setMode(clim, vMode)
                        : null,
                  ),
              ],
            ),
            if (vSetpoint != null)
              Row(
                children: [
                  IconButton(
                    key: Key('onecta-less-${clim.key}'),
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: clim.online && vSetpoint - clim.step >= clim.minSetpoint
                        ? () => controller.setSetpoint(clim, vSetpoint - clim.step)
                        : null,
                  ),
                  Expanded(
                    child: Text(
                      vTexts.onectaSetpoint(_degrees(vSetpoint)),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  IconButton(
                    key: Key('onecta-more-${clim.key}'),
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: clim.online && vSetpoint + clim.step <= clim.maxSetpoint
                        ? () => controller.setSetpoint(clim, vSetpoint + clim.step)
                        : null,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
