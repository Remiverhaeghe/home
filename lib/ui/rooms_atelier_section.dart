import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/atelier_link.dart';
import '../logic/house.dart';
import 'action_label.dart';
import 'dashboard_title.dart';

/// Range les dimensions des pièces dans un fichier que l'appli de travaux peut lire.
class RoomsAtelierSection extends StatelessWidget {
  const RoomsAtelierSection({super.key, required this.house, required this.saveFile});

  final House house;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;

  Future<void> _export(BuildContext pContext) async {
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vSaved = AppLocalizations.of(pContext).atelierSaved;
    final vBytes = Uint8List.fromList(utf8.encode(atelierRoomsJson(house)));
    if (await saveFile('home-pieces.json', vBytes)) {
      vMessenger.showSnackBar(SnackBar(content: Text(vSaved)));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vAny = atelierRooms(house).isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardTitle(icon: Icons.straighten, text: vTexts.atelierTitle),
          Text(vAny ? vTexts.atelierHint : vTexts.atelierNone, style: vTheme.bodySmall),
          if (vAny)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                key: const Key('atelier-export'),
                onPressed: () => _export(pContext),
                child: ActionLabel(Icons.upload, vTexts.atelierExport),
              ),
            ),
        ],
      ),
    );
  }
}
