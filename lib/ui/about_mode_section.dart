import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/home_mode.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import 'analysis_blocks.dart';
import 'theme.dart';

/// Rôle de l'appareil : normal, ou relais s'il reste à la maison pour relever les capteurs et, plus
/// tard, envoyer les mesures au serveur de la maison (pas encore disponible).
class AboutModeSection extends StatefulWidget {
  const AboutModeSection({super.key, required this.files, this.detail});

  final BackgroundFiles files;
  final DetailLog? detail;

  @override
  State<AboutModeSection> createState() => _AboutModeSectionState();
}

class _AboutModeSectionState extends State<AboutModeSection> {
  late Future<HomeMode> _mode = widget.files.homeMode();

  Future<void> _choose(HomeMode pMode) async {
    await widget.files.setHomeMode(pMode);
    await widget.detail?.note('mode', 'rôle de l\'appareil : ${pMode.name}');
    setState(() {
      _mode = Future.value(pMode);
    });
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<HomeMode>(
      future: _mode,
      builder: (pContext, pSnapshot) {
        final vMode = pSnapshot.data ?? HomeMode.normal;

        return AnalysisCard(
          icon: Icons.devices,
          color: HomeColors.of(pContext).humidity,
          title: vTexts.modeTitle,
          children: [
            const SizedBox(height: 8),
            SegmentedButton<HomeMode>(
              key: const Key('mode-appareil'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: HomeMode.normal, label: Text(vTexts.modeNormal)),
                ButtonSegment(value: HomeMode.relay, label: Text(vTexts.modeRelay)),
              ],
              selected: {vMode},
              onSelectionChanged: (pChoice) => _choose(pChoice.first),
            ),
            const SizedBox(height: 8),
            Text(vMode == HomeMode.relay ? vTexts.modeRelayHint : vTexts.modeNormalHint),
          ],
        );
      },
    );
  }
}
