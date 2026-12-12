import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/onecta.dart';
import '../logic/onecta_fan_controls.dart';
import '../state/onecta_controller.dart';

/// Vitesse du ventilateur et sens du flux d'air d'une unité du compte Onecta, pour son mode en
/// cours. Ne montre que ce que l'unité annonce comme modifiable ; chaque appui coûte une requête du
/// quota du jour.
class OnectaFanControls extends StatelessWidget {
  const OnectaFanControls({super.key, required this.clim, required this.controller});

  final OnectaClim clim;
  final OnectaController controller;

  static String _speedLabel(AppLocalizations pTexts, String pValue) => switch (pValue) {
    'auto' => pTexts.fanSpeedAuto,
    'quiet' => pTexts.fanSpeedQuiet,
    'fixed' => pTexts.fanSpeedFixed,
    _ => pValue,
  };

  static String _directionLabel(AppLocalizations pTexts, String pValue) => switch (pValue) {
    'stop' => pTexts.fanDirectionStop,
    'swing' => pTexts.fanDirectionSwing,
    'windNice' => pTexts.fanDirectionComfort,
    _ => pValue,
  };

  Future<void> _run(BuildContext pContext, Future<bool> Function() pSend) async {
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vFailed = AppLocalizations.of(pContext).acCommandFailed;
    if (!await pSend()) {
      vMessenger.showSnackBar(SnackBar(content: Text(vFailed)));
    }
  }

  Widget _choices(
    BuildContext pContext, {
    required String pKeyPrefix,
    required String pTitle,
    required OnectaFanChoice pChoice,
    required String Function(String) pLabel,
    required Future<bool> Function(String) pSend,
  }) {
    final vValues = pChoice.values.isEmpty ? [pChoice.value] : pChoice.values;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(pTitle, style: Theme.of(pContext).textTheme.bodySmall),
        Wrap(
          spacing: 8,
          children: [
            for (final vValue in vValues)
              ChoiceChip(
                key: Key('$pKeyPrefix-$vValue-${clim.key}'),
                label: Text(pLabel(vValue)),
                selected: pChoice.value == vValue,
                onSelected: !pChoice.settable || pChoice.value == vValue
                    ? null
                    : (_) => _run(pContext, () => pSend(vValue)),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext pContext) {
    final vMode = clim.mode;
    final vSettings = vMode == null ? null : clim.fan[vMode.api];
    if (!clim.on || vSettings == null || !vSettings.any) {
      return const SizedBox.shrink();
    }
    final vTexts = AppLocalizations.of(pContext);
    final vSpeed = vSettings.speed;
    final vLevel = vSettings.level;
    final vHorizontal = vSettings.horizontal;
    final vVertical = vSettings.vertical;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        key: Key('fan-${clim.key}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(vTexts.fanTitle, style: Theme.of(pContext).textTheme.titleSmall),
          if (vSpeed != null)
            _choices(
              pContext,
              pKeyPrefix: 'fan-speed',
              pTitle: vTexts.fanSpeedTitle,
              pChoice: vSpeed,
              pLabel: (pValue) => _speedLabel(vTexts, pValue),
              pSend: (pValue) => controller.setFanSpeed(clim, pValue),
            ),
          if (vSpeed?.value == 'fixed' && vLevel != null && vLevel.settable)
            _LevelSlider(
              key: Key('fan-level-${clim.key}'),
              level: vLevel,
              onSend: (pLevel) => _run(pContext, () => controller.setFanLevel(clim, pLevel)),
            ),
          if (vHorizontal != null)
            _choices(
              pContext,
              pKeyPrefix: 'fan-horizontal',
              pTitle: vTexts.fanHorizontal,
              pChoice: vHorizontal,
              pLabel: (pValue) => _directionLabel(vTexts, pValue),
              pSend: (pValue) => controller.setFanDirection(clim, pValue, pHorizontal: true),
            ),
          if (vVertical != null)
            _choices(
              pContext,
              pKeyPrefix: 'fan-vertical',
              pTitle: vTexts.fanVertical,
              pChoice: vVertical,
              pLabel: (pValue) => _directionLabel(vTexts, pValue),
              pSend: (pValue) => controller.setFanDirection(clim, pValue, pHorizontal: false),
            ),
        ],
      ),
    );
  }
}

/// Curseur du niveau fixe : suit le doigt, n'envoie qu'au relâchement (une requête du quota).
class _LevelSlider extends StatefulWidget {
  const _LevelSlider({super.key, required this.level, required this.onSend});

  final OnectaFanLevel level;
  final Future<void> Function(int pLevel) onSend;

  @override
  State<_LevelSlider> createState() => _LevelSliderState();
}

class _LevelSliderState extends State<_LevelSlider> {
  double? _dragging;

  @override
  Widget build(BuildContext pContext) {
    final vLevel = widget.level;
    final vValue = (_dragging ?? vLevel.value.toDouble()).clamp(
      vLevel.min.toDouble(),
      vLevel.max.toDouble(),
    );

    return Row(
      children: [
        Expanded(
          child: Slider(
            min: vLevel.min.toDouble(),
            max: vLevel.max.toDouble(),
            divisions: (vLevel.max - vLevel.min) ~/ vLevel.step,
            value: vValue,
            label: '${vValue.round()}',
            onChanged: (pValue) => setState(() => _dragging = pValue),
            onChangeEnd: (pValue) async {
              await widget.onSend(pValue.round());
              if (mounted) {
                setState(() => _dragging = null);
              }
            },
          ),
        ),
        Text(AppLocalizations.of(pContext).fanLevel(vValue.round())),
      ],
    );
  }
}
