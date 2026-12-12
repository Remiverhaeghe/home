import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/battery_notes.dart';
import '../logic/tp357.dart' show Tp357Battery;
import '../storage/background_files.dart';
import 'level_style.dart';

/// Icône de pile d'un palier : pleine en vert, moyenne et faible en orange et rouge. Le mot du
/// palier sert d'info-bulle et de texte pour le lecteur d'écran.
class BatteryIcon extends StatelessWidget {
  const BatteryIcon({super.key, required this.level, this.size = 22});

  final Tp357Battery level;
  final double size;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final (vIcon, vColor, vLabel) = switch (level) {
      Tp357Battery.full => (
        Icons.battery_full,
        levelStyle(pContext, StateLevel.ok).color,
        vTexts.batteryFull,
      ),
      Tp357Battery.medium => (
        Icons.battery_4_bar,
        levelStyle(pContext, StateLevel.watch).color,
        vTexts.batteryMedium,
      ),
      Tp357Battery.low => (
        Icons.battery_alert,
        levelStyle(pContext, StateLevel.alert).color,
        vTexts.batteryLow,
      ),
    };

    return Tooltip(
      message: vTexts.batteryTooltip(vLabel),
      child: Icon(vIcon, color: vColor, size: size, semanticLabel: vTexts.batteryTooltip(vLabel)),
    );
  }
}

/// Icône de pile d'un capteur, d'après `piles.json` ; rien tant qu'aucun palier n'a été vu.
class SensorBatteryIcon extends StatefulWidget {
  const SensorBatteryIcon({super.key, required this.files, required this.name});

  final BackgroundFiles files;
  final String name;

  @override
  State<SensorBatteryIcon> createState() => _SensorBatteryIconState();
}

class _SensorBatteryIconState extends State<SensorBatteryIcon> {
  late final Future<Map<String, BatteryNote>> _notes = widget.files.loadBatteries();

  @override
  Widget build(BuildContext pContext) {
    return FutureBuilder<Map<String, BatteryNote>>(
      future: _notes,
      builder: (pContext, pSnapshot) {
        final vNote = pSnapshot.data?[widget.name];

        return vNote == null
            ? const SizedBox.shrink()
            : BatteryIcon(key: Key('battery-${widget.name}'), level: vNote.level);
      },
    );
  }
}
