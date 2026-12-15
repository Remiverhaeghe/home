import 'dart:convert';
import 'dart:typed_data';
import 'dashboard_title.dart';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/error_log.dart';
import '../logic/log_anonymize.dart';
import '../storage/error_log_store.dart';

/// Le journal des erreurs : son texte, à enregistrer dans un fichier pour le joindre à un
/// signalement, et à vider. Rien n'est envoyé nulle part.
class ErrorLogView extends StatefulWidget {
  const ErrorLogView({super.key, required this.log, required this.saveFile, this.names = const []});

  final ErrorLogStore log;

  /// Noms de pièces et de capteurs à masquer dans la version anonymisée.
  final List<String> names;

  /// Enregistre un fichier choisi par l'utilisateur ; renvoie false s'il renonce.
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;

  @override
  State<ErrorLogView> createState() => _ErrorLogViewState();
}

class _ErrorLogViewState extends State<ErrorLogView> {
  late Future<String> _text = widget.log.read();

  Future<void> _save(String pText, {bool pAnonymous = false}) async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vSaved = await widget.saveFile(
      'home-journal.txt',
      Uint8List.fromList(
        utf8.encode(
          withVersionHeader(pAnonymous ? anonymizeLog(pText, pNames: widget.names) : pText),
        ),
      ),
    );
    if (vSaved) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.aboutSaved)));
    }
  }

  Future<void> _clear() async {
    await widget.log.clear();
    setState(() {
      _text = widget.log.read();
    });
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<String>(
      future: _text,
      builder: (pContext, pSnapshot) {
        final vText = pSnapshot.data ?? '';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.receipt_long, text: vTexts.aboutLogTitle),
            const SizedBox(height: 8),
            if (vText.isEmpty)
              Text(vTexts.aboutLogEmpty)
            else ...[
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _save(vText),
                    icon: const Icon(Icons.ios_share),
                    label: Text(vTexts.aboutSave),
                  ),
                  OutlinedButton.icon(
                    key: const Key('log-save-anonymous'),
                    onPressed: () => _save(vText, pAnonymous: true),
                    icon: const Icon(Icons.upload),
                    label: Text(vTexts.aboutSaveAnonymous),
                  ),
                  OutlinedButton.icon(
                    onPressed: _clear,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(vTexts.aboutClear),
                  ),
                ],
              ),
              ExpansionTile(
                key: const Key('error-log-body'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                leading: const Icon(Icons.article_outlined),
                title: Text(vTexts.journalShow(const LineSplitter().convert(vText).length)),
                children: [
                  SelectableText(
                    vText,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
