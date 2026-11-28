import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/airing.dart';
import '../logic/relay.dart';
import '../state/relay_controller.dart';
import '../storage/background_files.dart';
import 'airing_settings_dialog.dart';

/// Scénario Aération : envoie l'impulsion à chaque Velux, puis rappelle au bout de
/// la durée choisie de refermer ou de renvoyer l'impulsion. Un second appui annule le rappel.
class AiringChip extends StatefulWidget {
  const AiringChip({super.key, required this.relays, required this.files, required this.clock});

  final RelayController relays;
  final BackgroundFiles files;
  final DateTime Function() clock;

  @override
  State<AiringChip> createState() => _AiringChipState();
}

class _AiringChipState extends State<AiringChip> {
  DateTime? _until;
  var _settings = const AiringSettings();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final vUntil = await widget.files.airingUntil();
    final vSettings = await widget.files.airingSettings();
    if (mounted) {
      setState(() {
        _until = vUntil;
        _settings = vSettings;
      });
    }
  }

  List<RelayButton> get _velux =>
      widget.relays.buttons.where((pButton) => pButton.kind == RelayKind.velux).toList();

  Future<void> _toggle() async {
    if (_until != null) {
      setState(() => _until = null);
      await widget.files.setAiringUntil(null);

      return;
    }
    for (final vButton in _velux.where((pButton) => _settings.opens(pButton.name))) {
      await widget.relays.press(vButton);
    }
    final vUntil = widget.clock().add(Duration(minutes: _settings.minutes));
    if (mounted) {
      setState(() => _until = vUntil);
    }
    await widget.files.setAiringUntil(vUntil);
  }

  Future<void> _edit() async {
    final vChosen = await showAiringSettingsDialog(
      context,
      pCurrent: _settings,
      pVeluxNames: [for (final vButton in _velux) vButton.name],
    );
    if (vChosen == null) {
      return;
    }
    setState(() => _settings = vChosen);
    await widget.files.setAiringSettings(vChosen);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    if (_velux.isEmpty) {
      return const SizedBox.shrink();
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilterChip(
          key: const Key('scenario-airing'),
          label: Text(vTexts.planScenarioAiring(_settings.minutes)),
          selected: _until != null,
          onSelected: (_) => _toggle(),
        ),
        IconButton(
          key: const Key('airing-settings'),
          tooltip: vTexts.airingSettingsTitle,
          icon: const Icon(Icons.tune),
          onPressed: _edit,
        ),
      ],
    );
  }
}
