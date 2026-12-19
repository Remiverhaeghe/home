import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/battery_history.dart';
import '../logic/battery_notes.dart';
import '../logic/house.dart';
import '../logic/read_health.dart';
import '../logic/signal_notes.dart';
import '../logic/silent_cause.dart';
import '../logic/tp357.dart' show Tp357Battery;
import '../storage/background_files.dart';
import 'analysis_blocks.dart';
import 'dashboard_title.dart';
import 'key_tiles.dart';
import 'theme.dart';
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

/// Lignes réunies par pièce, la pièce au signal le plus faible en tête ; les capteurs sans pièce
/// ferment la liste. Une pièce sans signal vu passe après celles qui en ont un.
List<({String room, List<SignalRow> rows})> groupSignalByRoom(
  List<SignalRow> pRows,
  String Function(String pSensor) pRoomOf,
) {
  final vByRoom = <String, List<SignalRow>>{};
  for (final vRow in pRows) {
    vByRoom.putIfAbsent(pRoomOf(vRow.name).trim(), () => []).add(vRow);
  }
  final vRooms = vByRoom.keys.toList()
    ..sort((pA, pB) {
      if (pA.isEmpty || pB.isEmpty) {
        return pA.isEmpty ? (pB.isEmpty ? 0 : 1) : -1;
      }

      return compareSignal(
        (name: pA, rssi: _weakest(vByRoom[pA]!)),
        (name: pB, rssi: _weakest(vByRoom[pB]!)),
      );
    });

  return [for (final vRoom in vRooms) (room: vRoom, rows: vByRoom[vRoom]!)];
}

int? _weakest(List<SignalRow> pRows) {
  int? rWeakest;
  for (final vRow in pRows) {
    final vRssi = vRow.signal.medianRssi;
    if (vRssi != null && (rWeakest == null || vRssi < rWeakest)) {
      rWeakest = vRssi;
    }
  }

  return rWeakest;
}

/// Réception Bluetooth et pile de chaque capteur : un capteur à signal faible est la première
/// cause d'un capteur « muet », et la durée d'un palier de pile aide à prévoir son changement.
class SignalSection extends StatefulWidget {
  const SignalSection({super.key, required this.files, this.house, this.clock = DateTime.now});

  final BackgroundFiles files;

  /// Maison : avec elle, les capteurs sont réunis par pièce.
  final House? house;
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

  /// Les chiffres d'un capteur : signal, pile, autonomie estimée.
  List<KeyTile> _tiles(BuildContext pContext, AppLocalizations pTexts, SignalRow pRow) {
    final vColors = HomeColors.of(pContext);
    final vQuality = pRow.signal.quality;
    final vBattery = pRow.battery;
    final vOutlook = pRow.outlook;
    final vSince = vOutlook.since;
    final vLeft = vOutlook.estimatedLeft;
    final vPrevious = vOutlook.previousStage;

    return [
      KeyTile(
        icon: Icons.signal_cellular_alt,
        label: vQuality == null
            ? pTexts.tileSignal
            : switch (vQuality) {
                SignalQuality.good => pTexts.tileSignalGood,
                SignalQuality.fair => pTexts.tileSignalFair,
                SignalQuality.weak => pTexts.tileSignalWeak,
              },
        value: vQuality == null ? pTexts.tileNotSeen : pTexts.tileDbm(pRow.signal.medianRssi!),
        detail: vQuality == null
            ? pTexts.tileIn24Hours
            : pTexts.tileSeenHours(pRow.signal.hoursSeen),
        color: levelStyle(pContext, _levelOf(vQuality)).color,
        valueKey: Key('signal-rssi-${pRow.name}'),
      ),
      if (vBattery != null)
        KeyTile(
          icon: Icons.battery_std,
          label: pTexts.tileBattery,
          value: _batteryLabel(pTexts, vBattery.level),
          detail: vSince == null
              ? null
              : pTexts.tileSinceDays(widget.clock().difference(vSince).inDays),
          color: vBattery.level == Tp357Battery.low ? vColors.warning : vColors.good,
          valueKey: Key('signal-battery-${pRow.name}'),
        ),
      if (vBattery != null)
        KeyTile(
          icon: Icons.hourglass_bottom,
          label: pTexts.tileNextStage,
          value: vLeft == null || vPrevious == null
              ? pTexts.tileNotYet
              : pTexts.tileAboutDays(vLeft.inDays),
          detail: vLeft == null || vPrevious == null
              ? pTexts.tileNoDropYet
              : pTexts.tilePreviousStage(vPrevious.inDays),
          color: vColors.humidity,
          valueKey: Key('signal-left-${pRow.name}'),
        ),
    ];
  }

  /// Ce qu'il faut faire, en une ligne : capteur à la limite, cause probable d'un silence.
  List<String> _alerts(AppLocalizations pTexts, SignalRow pRow) => [
    if (pRow.relay) pTexts.signalRelay,
    if (pRow.cause case final SilentCause vCause)
      switch (vCause) {
        SilentCause.lowBattery => pTexts.causeLowBattery,
        SilentCause.notSeen => pTexts.causeNotSeen,
        SilentCause.weakSignal => pTexts.causeWeakSignal(pRow.signal.medianRssi ?? 0),
        SilentCause.phone => pTexts.causePhone,
      },
  ];

  List<Widget> _rowWidgets(BuildContext pContext, AppLocalizations pTexts, SignalRow pRow) {
    final vStyle = levelStyle(pContext, _levelOf(pRow.signal.quality));

    return [
      const SizedBox(height: 10),
      Row(
        children: [
          Icon(vStyle.icon, size: 18, color: vStyle.color),
          const SizedBox(width: 8),
          Expanded(child: Text(pRow.name, style: Theme.of(pContext).textTheme.titleSmall)),
        ],
      ),
      const SizedBox(height: 6),
      KeyTileGrid(tiles: _tiles(pContext, pTexts, pRow)),
      for (final vLine in _alerts(pTexts, pRow))
        InfoLine(
          icon: Icons.lightbulb_outline,
          color: HomeColors.of(pContext).warning,
          text: vLine,
        ),
    ];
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
                DashboardTitle(
                  icon: Icons.signal_cellular_alt,
                  text: vTexts.signalTitle,
                  hint: vTexts.signalHint,
                  hintKey: const Key('signal-hint'),
                ),
                if (widget.house == null)
                  for (final vRow in vRows) ..._rowWidgets(pContext, vTexts, vRow)
                else
                  for (final vGroup in groupSignalByRoom(
                    vRows,
                    (pName) => widget.house!.placeOf(pName).room,
                  )) ...[
                    const SizedBox(height: 14),
                    Text(
                      vGroup.room.isEmpty ? vTexts.signalNoRoom : vGroup.room,
                      key: Key('signal-room-${vGroup.room}'),
                      style: Theme.of(pContext).textTheme.titleSmall?.copyWith(
                        color: Theme.of(pContext).colorScheme.primary,
                      ),
                    ),
                    for (final vRow in vGroup.rows) ..._rowWidgets(pContext, vTexts, vRow),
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
