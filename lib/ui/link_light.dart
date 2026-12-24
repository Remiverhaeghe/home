import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/read_health.dart';
import '../logic/sensor_link.dart';
import '../storage/background_files.dart';
import 'level_style.dart';

/// Feu de liaison d'un capteur : un rond vert, orange ou rouge, avec son mot en info-bulle et pour
/// le lecteur d'écran. Rien tant qu'aucun tour de relevé n'est compté.
class LinkLight extends StatelessWidget {
  const LinkLight({super.key, required this.level, this.size = 14});

  final LinkLevel level;
  final double size;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final (vLevel, vLabel) = switch (level) {
      LinkLevel.good => (StateLevel.ok, vTexts.linkGood),
      LinkLevel.shaky => (StateLevel.watch, vTexts.linkShaky),
      LinkLevel.lost => (StateLevel.alert, vTexts.linkLost),
      LinkLevel.unknown => (StateLevel.off, vTexts.linkUnknown),
    };

    return Tooltip(
      message: vLabel,
      child: Semantics(
        label: vLabel,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: levelStyle(pContext, vLevel).color,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// Feu de liaison d'un capteur, d'après `sante-releves.json` ; rien sans tour compté.
class SensorLinkLight extends StatefulWidget {
  const SensorLinkLight({super.key, required this.files, required this.name, required this.clock});

  final BackgroundFiles files;
  final String name;
  final DateTime Function() clock;

  @override
  State<SensorLinkLight> createState() => _SensorLinkLightState();
}

class _SensorLinkLightState extends State<SensorLinkLight> {
  late final Future<ReadHealth> _health = widget.files.loadHealth();

  @override
  Widget build(BuildContext pContext) => FutureBuilder<ReadHealth>(
    future: _health,
    builder: (pContext, pSnapshot) {
      final vHealth = pSnapshot.data;
      if (vHealth == null) {
        return const SizedBox.shrink();
      }
      final vLevel = linkLevel(vHealth.of(widget.name), widget.clock());

      return vLevel == LinkLevel.unknown
          ? const SizedBox.shrink()
          : LinkLight(key: Key('link-${widget.name}'), level: vLevel);
    },
  );
}
