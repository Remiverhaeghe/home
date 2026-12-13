import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Demande le mot de passe d'une sauvegarde : à choisir (avec confirmation) pour l'enregistrer
/// chiffrée, ou à saisir pour relire une sauvegarde chiffrée. Rend le mot de passe, null si annulé.
class BackupPasswordDialog extends StatefulWidget {
  const BackupPasswordDialog({super.key, required this.confirm});

  /// Vrai pour choisir un mot de passe : un second champ le fait répéter.
  final bool confirm;

  @override
  State<BackupPasswordDialog> createState() => _BackupPasswordDialogState();
}

class _BackupPasswordDialogState extends State<BackupPasswordDialog> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  void _submit(AppLocalizations pTexts) {
    if (_password.text.isEmpty) {
      return;
    }
    if (widget.confirm && _password.text != _again.text) {
      setState(() => _error = pTexts.backupPasswordMismatch);

      return;
    }
    Navigator.pop(context, _password.text);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(widget.confirm ? vTexts.backupEncryptTitle : vTexts.backupAskPasswordTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.confirm) ...[Text(vTexts.backupEncryptBody), const SizedBox(height: 12)],
          TextField(
            key: const Key('backup-password'),
            controller: _password,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(labelText: vTexts.backupPassword),
          ),
          if (widget.confirm)
            TextField(
              key: const Key('backup-password-again'),
              controller: _again,
              obscureText: true,
              decoration: InputDecoration(labelText: vTexts.backupPasswordAgain, errorText: _error),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        FilledButton(
          key: const Key('backup-password-go'),
          onPressed: () => _submit(vTexts),
          child: Text(widget.confirm ? vTexts.backupEncryptGo : vTexts.backupAskPasswordGo),
        ),
      ],
    );
  }
}
