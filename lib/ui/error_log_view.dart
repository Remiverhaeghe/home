import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/error_log.dart';
import '../logic/log_anonymize.dart';
import '../storage/error_log_store.dart';
import 'action_label.dart';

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
            Text(vTexts.aboutLogTitle, style: Theme.of(pContext).textTheme.titleMedium),
            const SizedBox(height: 8),
            if (vText.isEmpty)
              Text(vTexts.aboutLogEmpty)
            else ...[
              SelectableText(vText, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _save(vText),
                    icon: const Icon(Icons.ios_share),
                    label: Text(vTexts.aboutSave),
                  ),
                  OutlinedButton(
                    key: const Key('log-save-anonymous'),
                    onPressed: () => _save(vText, pAnonymous: true),
                    child: ActionLabel(Icons.upload, vTexts.aboutSaveAnonymous),
                  ),
                  OutlinedButton(
                    onPressed: _clear,
                    child: ActionLabel(Icons.delete_outline, vTexts.aboutClear),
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
