import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/old_readings.dart';
import '../state/sensors_controller.dart';
import 'action_label.dart';
import 'dashboard_title.dart';

/// Relevés de plus de deux ans : enregistrés dans un CSV compressé, puis retirés. Le fichier est
/// écrit avant tout retrait : sans fichier, rien ne part.
class OldReadingsSection extends StatelessWidget {
  const OldReadingsSection({
    super.key,
    required this.controller,
    required this.saveFile,
    required this.now,
  });

  final SensorsController controller;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;
  final DateTime now;

  Future<void> _archive(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vCsv = oldReadingsCsv(controller.sensors, now);
    final vBytes = Uint8List.fromList(GZipCodec().encode(utf8.encode(vCsv)));
    if (!await saveFile(oldReadingsFileName(now), vBytes)) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.oldReadingsFailed)));

      return;
    }
    final vRemoved = await controller.removeOldReadings(now);
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.oldReadingsDone(vRemoved))));
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: controller,
      builder: (pContext, _) {
        final vCount = oldReadingCount(controller.sensors, now);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.archive_outlined, text: vTexts.oldReadingsTitle),
            const SizedBox(height: 8),
            if (vCount == 0)
              Text(vTexts.oldReadingsNone, key: const Key('old-none'))
            else ...[
              Text(vTexts.oldReadingsHint(vCount), key: const Key('old-hint')),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  key: const Key('old-archive'),
                  onPressed: () => _archive(pContext),
                  child: ActionLabel(Icons.archive_outlined, vTexts.oldReadingsArchive),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
