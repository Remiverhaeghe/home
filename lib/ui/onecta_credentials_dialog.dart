import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Saisie de l'identifiant et du secret de l'application Daikin. Le secret est masqué et n'est
/// jamais rempli d'avance.
Future<({String id, String secret})?> askOnectaCredentials(
  BuildContext pContext, {
  String pId = '',
}) => showDialog<({String id, String secret})>(
  context: pContext,
  builder: (_) => _CredentialsDialog(pId: pId),
);

class _CredentialsDialog extends StatefulWidget {
  const _CredentialsDialog({required this.pId});

  final String pId;

  @override
  State<_CredentialsDialog> createState() => _CredentialsDialogState();
}

class _CredentialsDialogState extends State<_CredentialsDialog> {
  late final _id = TextEditingController(text: widget.pId);
  final _secret = TextEditingController();

  @override
  void dispose() {
    _id.dispose();
    _secret.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.onectaCredentialsEdit),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(vTexts.onectaCredentialsHelp),
            TextField(
              key: const Key('onecta-id'),
              controller: _id,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(labelText: vTexts.onectaClientId),
            ),
            TextField(
              key: const Key('onecta-secret'),
              controller: _secret,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(labelText: vTexts.onectaClientSecret),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(pContext).pop(),
          child: Text(MaterialLocalizations.of(pContext).cancelButtonLabel),
        ),
        TextButton(
          key: const Key('onecta-save'),
          onPressed: () =>
              Navigator.of(pContext).pop((id: _id.text.trim(), secret: _secret.text.trim())),
          child: ActionLabel(Icons.check, vTexts.onectaSave),
        ),
      ],
    );
  }
}
