import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/battery_history.dart';
import '../logic/battery_notes.dart';
import '../logic/read_health.dart';
import '../logic/signal_notes.dart';
import '../logic/silent_cause.dart';
import '../logic/tp357.dart' show Tp357Battery;
import '../storage/background_files.dart';
import 'level_style.dart';

/// Ce que `signal.json`, `piles.json` et `piles-historique.json` disent d'un capteur.
typedef SignalRow = ({
  String name,
  SignalSummary signal,
  BatteryNote? battery,
  BatteryOutlook outlook,
  SilentCause? cause,
  bool relay,
});

/// Lignes de la section, une par capteur vu dans l'un des trois fichiers, les signaux les plus
/// faibles d'abord.
Future<List<SignalRow>> loadSignalRows(BackgroundFiles pFiles, DateTime pNow) async {
  final vSignals = await pFiles.loadSignals();
  final vBatteries = await pFiles.loadBatteries();
  final vHistory = await pFiles.loadBatteryHistory();
  final vHealth = (await pFiles.loadHealth()).sensors;
  final vNames = {...vSignals.keys, ...vBatteries.keys}.toList()..sort();

  final vRows = [
    for (final vName in vNames)
      (
        name: vName,
        signal: summarizeSignal(vSignals[vName] ?? const [], pNow),
        battery: vBatteries[vName],
        outlook: batteryOutlook(vHistory[vName] ?? const [], pNow),
        cause: silentCause(
          pLink: vHealth[vName] == null ? null : linkQuality(vHealth[vName]!, pNow),
          pSignal: summarizeSignal(vSignals[vName] ?? const [], pNow),
          pBattery: vBatteries[vName]?.level,
        ),
        relay: signalNeedsRelay(vSignals[vName] ?? const [], pNow),
      ),
  ];

  return vRows..sort(
    (pA, pB) => compareSignal(
      (name: pA.name, rssi: pA.signal.medianRssi),
      (name: pB.name, rssi: pB.signal.medianRssi),
    ),
  );
}

/// Réception Bluetooth et pile de chaque capteur : un capteur à signal faible est la première
/// cause d'un capteur « muet », et la durée d'un palier de pile aide à prévoir son changement.
class SignalSection extends StatefulWidget {
  const SignalSection({super.key, required this.files, this.clock = DateTime.now});

  final BackgroundFiles files;
  final DateTime Function() clock;

  @override
  State<SignalSection> createState() => _SignalSectionState();
}

class _SignalSectionState extends State<SignalSection> {
  late final Future<List<SignalRow>> _rows = loadSignalRows(widget.files, widget.clock());

  String _batteryLabel(AppLocalizations pTexts, Tp357Battery pLevel) => switch (pLevel) {
    Tp357Battery.full => pTexts.batteryFull,
    Tp357Battery.medium => pTexts.batteryMedium,
    Tp357Battery.low => pTexts.batteryLow,
  };

  List<String> _lines(AppLocalizations pTexts, SignalRow pRow) {
    final vQuality = pRow.signal.quality;
    final rLines = <String>[
      if (vQuality == null)
        pTexts.signalNone
      else
        pTexts.signalLine(
          switch (vQuality) {
            SignalQuality.good => pTexts.signalGood,
            SignalQuality.fair => pTexts.signalFair,
            SignalQuality.weak => pTexts.signalWeak,
          },
          pRow.signal.medianRssi!,
          pRow.signal.hoursSeen,
        ),
    ];
    final vBattery = pRow.battery;
    final vOutlook = pRow.outlook;
    if (vBattery != null) {
      final vSince = vOutlook.since;
      rLines.add(
        vSince == null
            ? pTexts.batteryNow(_batteryLabel(pTexts, vBattery.level))
            : pTexts.batterySince(
                _batteryLabel(pTexts, vBattery.level),
                widget.clock().difference(vSince).inDays,
              ),
      );
      final vLeft = vOutlook.estimatedLeft;
      final vPrevious = vOutlook.previousStage;
      rLines.add(
        vLeft == null || vPrevious == null
            ? pTexts.batteryNoDrop
            : pTexts.batteryEstimate(vLeft.inDays, vPrevious.inDays),
      );
    }

    if (pRow.relay) {
      rLines.add(pTexts.signalRelay);
    }
    final vCause = pRow.cause;
    if (vCause != null) {
      rLines.add(switch (vCause) {
        SilentCause.lowBattery => pTexts.causeLowBattery,
        SilentCause.notSeen => pTexts.causeNotSeen,
        SilentCause.weakSignal => pTexts.causeWeakSignal(pRow.signal.medianRssi ?? 0),
        SilentCause.phone => pTexts.causePhone,
      });
    }

    return rLines;
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<List<SignalRow>>(
      future: _rows,
      builder: (pContext, pSnapshot) {
        final vRows = pSnapshot.data;
        if (vRows == null || vRows.isEmpty) {
          return const SizedBox.shrink();
        }

        return Card(
          key: const Key('signal-section'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(vTexts.signalTitle, style: Theme.of(pContext).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(vTexts.signalHint, style: Theme.of(pContext).textTheme.bodySmall),
                for (final vRow in vRows) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        levelStyle(pContext, _levelOf(vRow.signal.quality)).icon,
                        size: 18,
                        color: levelStyle(pContext, _levelOf(vRow.signal.quality)).color,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(vRow.name, style: Theme.of(pContext).textTheme.titleSmall),
                      ),
                    ],
                  ),
                  for (final vLine in _lines(vTexts, vRow))
                    Padding(
                      padding: const EdgeInsets.only(left: 26),
                      child: Text(vLine, style: Theme.of(pContext).textTheme.bodySmall),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Qualité du signal dans la table d'états commune.
StateLevel _levelOf(SignalQuality? pQuality) => switch (pQuality) {
  SignalQuality.good => StateLevel.ok,
  SignalQuality.fair => StateLevel.watch,
  SignalQuality.weak => StateLevel.alert,
  null => StateLevel.off,
};
