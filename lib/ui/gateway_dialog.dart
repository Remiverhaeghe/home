import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/gateway.dart';
import 'action_label.dart';

/// Réglage de la passerelle de la maison : adresse, port et jeton affichés par la passerelle au
/// lancement. Rend le nouveau réglage, ou null si on annule.
Future<Gateway?> askGateway(BuildContext pContext, Gateway pCurrent) => showDialog<Gateway>(
  context: pContext,
  builder: (_) => _GatewayDialog(current: pCurrent),
);

class _GatewayDialog extends StatefulWidget {
  const _GatewayDialog({required this.current});

  final Gateway current;

  @override
  State<_GatewayDialog> createState() => _GatewayDialogState();
}

class _GatewayDialogState extends State<_GatewayDialog> {
  late final _host = TextEditingController(text: widget.current.host);
  late final _port = TextEditingController(text: '${widget.current.port}');
  late final _token = TextEditingController(text: widget.current.token);

  Gateway get _value => widget.current.copyWith(
    host: _host.text.trim(),
    port: int.tryParse(_port.text.trim()) ?? 0,
    token: _token.text.trim(),
  );

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _token.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    // Tout le dialogue se reconstruit à chaque frappe : le bouton suit la validité du réglage
    return ListenableBuilder(
      listenable: Listenable.merge([_host, _port, _token]),
      builder: (pContext, _) => AlertDialog(
        title: Text(vTexts.gatewayTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(vTexts.gatewayDialogHint),
              const SizedBox(height: 12),
              TextField(
                key: const Key('gateway-host'),
                controller: _host,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: vTexts.gatewayHost),
              ),
              TextField(
                key: const Key('gateway-port'),
                controller: _port,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: vTexts.pcBridgePort),
              ),
              TextField(
                key: const Key('gateway-token'),
                controller: _token,
                obscureText: true,
                decoration: InputDecoration(labelText: vTexts.pcBridgeToken),
              ),
              if (!_value.isValid && _host.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(vTexts.pcBridgeInvalid, key: const Key('gateway-invalid')),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(pContext),
            child: ActionLabel(Icons.close, vTexts.cancel),
          ),
          FilledButton(
            key: const Key('gateway-save'),
            onPressed: _value.isValid ? () => Navigator.pop(pContext, _value) : null,
            child: ActionLabel(Icons.check, vTexts.pcBridgeSave),
          ),
        ],
      ),
    );
  }
}
