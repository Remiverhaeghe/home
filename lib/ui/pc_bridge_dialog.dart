import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/pc_bridge.dart';
import 'action_label.dart';

/// Réglage du pont vers l'ordinateur : adresse, port et jeton affichés par le récepteur. Rend le
/// nouveau réglage, ou null si on annule.
Future<PcBridge?> askPcBridge(BuildContext pContext, PcBridge pCurrent) => showDialog<PcBridge>(
  context: pContext,
  builder: (_) => _PcBridgeDialog(current: pCurrent),
);

class _PcBridgeDialog extends StatefulWidget {
  const _PcBridgeDialog({required this.current});

  final PcBridge current;

  @override
  State<_PcBridgeDialog> createState() => _PcBridgeDialogState();
}

class _PcBridgeDialogState extends State<_PcBridgeDialog> {
  late final _host = TextEditingController(text: widget.current.host);
  late final _port = TextEditingController(text: '${widget.current.port}');
  late final _token = TextEditingController(text: widget.current.token);
  late var _nightly = widget.current.nightly;

  PcBridge get _value => PcBridge(
    host: _host.text.trim(),
    port: int.tryParse(_port.text.trim()) ?? 0,
    token: _token.text.trim(),
    nightly: _nightly,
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
        title: Text(vTexts.pcBridgeTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(vTexts.pcBridgeHint),
              const SizedBox(height: 12),
              TextField(
                key: const Key('pc-host'),
                controller: _host,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: vTexts.pcBridgeHost),
              ),
              TextField(
                key: const Key('pc-port'),
                controller: _port,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: vTexts.pcBridgePort),
              ),
              TextField(
                key: const Key('pc-token'),
                controller: _token,
                obscureText: true,
                decoration: InputDecoration(labelText: vTexts.pcBridgeToken),
              ),
              SwitchListTile(
                key: const Key('pc-nightly'),
                contentPadding: EdgeInsets.zero,
                title: Text(vTexts.pcBridgeNightly),
                subtitle: Text(vTexts.pcBridgeNightlyHint),
                value: _nightly,
                onChanged: (pOn) => setState(() => _nightly = pOn),
              ),
              if (!_value.isValid && _host.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(vTexts.pcBridgeInvalid, key: const Key('pc-invalid')),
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
            key: const Key('pc-save'),
            onPressed: _value.isValid ? () => Navigator.pop(pContext, _value) : null,
            child: ActionLabel(Icons.check, vTexts.pcBridgeSave),
          ),
        ],
      ),
    );
  }
}
