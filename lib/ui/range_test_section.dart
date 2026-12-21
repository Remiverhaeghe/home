import 'dart:async';
import 'dashboard_title.dart';

import 'package:flutter/material.dart';

import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/first_within.dart';
import '../storage/background_files.dart';
import 'expandable_text.dart';

/// Délai laissé à chaque capteur pour donner une mesure pendant le test de portée.
const rangeTestWait = Duration(seconds: 15);

/// Test de portée : demande une mesure à chaque capteur suivi, là où l'on se trouve, et dit en
/// combien de secondes elle arrive, ou qu'elle n'est pas venue. À faire hors d'un tour de relevé,
/// le capteur ne parlant qu'à un appareil à la fois.
class RangeTestSection extends StatefulWidget {
  const RangeTestSection({
    super.key,
    required this.files,
    required this.link,
    this.wait = rangeTestWait,
  });

  final BackgroundFiles files;
  final Tp357Link link;
  final Duration wait;

  @override
  State<RangeTestSection> createState() => _RangeTestSectionState();
}

class _RangeTestSectionState extends State<RangeTestSection> {
  /// Résultat par capteur : durée de la mesure, ou null quand elle n'est pas venue.
  final _results = <String, Duration?>{};
  var _running = false;

  Future<void> _run() async {
    setState(() {
      _running = true;
      _results.clear();
    });
    for (final vDevice in await widget.files.loadFollowed()) {
      final vStart = DateTime.now();
      Duration? vTook;
      try {
        await firstWithin(widget.link.live(vDevice.id), widget.wait);
        vTook = DateTime.now().difference(vStart);
      } on Object {
        // Hors de portée, Bluetooth coupé ou capteur occupé : le test le dit, sans détail
        vTook = null;
      }
      if (!mounted) {
        return;
      }
      setState(() => _results[vDevice.name] = vTook);
    }
    if (mounted) {
      setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.bluetooth_searching, text: vTexts.rangeTestTitle),
            const SizedBox(height: 4),
            ExpandableText(vTexts.rangeTestHint),
            const SizedBox(height: 8),
            FilledButton.tonal(
              key: const Key('range-test'),
              onPressed: _running ? null : _run,
              child: Text(_running ? vTexts.rangeTestRunning : vTexts.rangeTestRun),
            ),
            for (final vEntry in _results.entries)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  vEntry.value == null
                      ? vTexts.rangeTestFail(vEntry.key)
                      : vTexts.rangeTestOk(vEntry.key, vEntry.value!.inSeconds),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
