import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../background/notify/alert_notifier.dart';
import '../logic/alerts.dart';
import '../storage/background_files.dart';
import 'dashboard_title.dart';
import 'expandable_text.dart';

/// Niveau de chaque sorte d'alerte : il décide du canal de notification et de ce qui sonne
/// pendant les heures silencieuses. Écrit dans un fichier lu par le service.
class AlertLevelsSection extends StatefulWidget {
  const AlertLevelsSection({super.key, required this.files, this.notifier});

  final BackgroundFiles files;

  /// Pour envoyer une notification d'essai ; sans lui, pas de bouton.
  final AlertNotifier? notifier;

  @override
  State<AlertLevelsSection> createState() => _AlertLevelsSectionState();
}

class _AlertLevelsSectionState extends State<AlertLevelsSection> {
  Map<AlertKind, AlertLevel>? _chosen;

  @override
  void initState() {
    super.initState();
    widget.files.alertLevels().then((pLevels) {
      if (mounted) {
        setState(() => _chosen = pLevels);
      }
    });
  }

  Future<void> _set(AlertKind pKind, AlertLevel pLevel) async {
    final vNext = {...?_chosen, pKind: pLevel};
    setState(() => _chosen = vNext);
    await widget.files.setAlertLevels(vNext);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vChosen = _chosen;
    if (vChosen == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: Icons.notification_important_outlined, text: vTexts.alertLevelsTitle),
        ExpandableText(vTexts.alertLevelsHint),
        for (final vKind in AlertKind.values)
          Row(
            children: [
              Expanded(child: Text(vTexts.alertKindName(vKind.name))),
              DropdownButton<AlertLevel>(
                key: Key('level-${vKind.name}'),
                value: alertLevel(vKind, vChosen),
                items: [
                  for (final vLevel in AlertLevel.values)
                    DropdownMenuItem(
                      value: vLevel,
                      child: Text(vTexts.alertLevelName(vLevel.name)),
                    ),
                ],
                onChanged: (pLevel) => pLevel == null ? null : _set(vKind, pLevel),
              ),
            ],
          ),
        if (widget.notifier != null)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const Key('alert-test'),
              onPressed: () => widget.notifier!.show(const [
                SensorAlert(sensorName: 'Essai', kind: AlertKind.ventilate),
              ], _chosen ?? const {}),
              icon: const Icon(Icons.notifications_active_outlined),
              label: Text(vTexts.alertTest),
            ),
          ),
      ],
    );
  }
}
