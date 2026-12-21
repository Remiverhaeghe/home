import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/gateway.dart';
import '../net/gateway_link.dart';
import '../storage/gateway_store.dart';
import 'action_label.dart';
import 'gateway_dialog.dart';
import 'units_scope.dart';
import 'expandable_text.dart';

/// Réglages : la passerelle de la maison (Arduino UNO Q ou autre machine Linux) qui relève les
/// capteurs quand le téléphone est loin. Régler, tester, et la date de la dernière reprise.
class GatewaySection extends StatefulWidget {
  const GatewaySection({super.key, required this.store, required this.link});

  final GatewayStore store;
  final GatewayLink link;

  @override
  State<GatewaySection> createState() => _GatewaySectionState();
}

class _GatewaySectionState extends State<GatewaySection> {
  late Future<Gateway> _gateway = widget.store.load();
  String? _message;
  var _busy = false;

  Future<void> _edit(Gateway pCurrent) async {
    final vNew = await askGateway(context, pCurrent);
    if (vNew == null || !mounted) {
      return;
    }
    await widget.store.save(vNew);
    if (mounted) {
      setState(() {
        _gateway = widget.store.load();
        _message = null;
      });
    }
  }

  Future<void> _test(Gateway pGateway) async {
    final vTexts = AppLocalizations.of(context);
    setState(() => _busy = true);
    String vMessage;
    try {
      final vStatus = jsonDecode(await widget.link.status(pGateway));
      final vSensors = vStatus is Map<String, Object?> && vStatus['capteurs'] is List<Object?>
          ? (vStatus['capteurs']! as List<Object?>).length
          : 0;
      vMessage = vTexts.gatewayTestOk(vSensors);
    } on GatewayLinkException catch (pError) {
      vMessage = vTexts.gatewayTestFailed(pError.reason);
    } on FormatException {
      vMessage = vTexts.gatewayTestFailed('?');
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _message = vMessage;
      });
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vSmall = Theme.of(pContext).textTheme.bodySmall;

    return FutureBuilder<Gateway>(
      future: _gateway,
      builder: (pContext, pSnapshot) {
        final vGateway = pSnapshot.data ?? const Gateway();
        final vLast = vGateway.lastSync;

        return Column(
          key: const Key('gateway-section'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vTexts.gatewayTitle, style: Theme.of(pContext).textTheme.titleMedium),
            const SizedBox(height: 4),
            ExpandableText(vTexts.gatewayHint, style: vSmall),
            const SizedBox(height: 4),
            Text(
              !vGateway.isValid
                  ? vTexts.gatewayNotSet
                  : vLast == null
                  ? vTexts.gatewayNever
                  : vTexts.gatewayLast(
                      DateFormat.MMMd(Localizations.localeOf(pContext).toString()).format(vLast),
                      UnitsScope.of(pContext).time(vLast),
                    ),
              key: const Key('gateway-state'),
            ),
            if (vGateway.isValid)
              if (vGateway.state case final GatewayState vState) ...[
                Text(
                  vState.isSilent
                      ? vTexts.gatewaySilent
                      : vTexts.gatewayState(vState.heard, vState.total),
                  key: const Key('gateway-heard'),
                  style: vGateway.isSilent || vState.isPartial
                      ? vSmall?.copyWith(color: Theme.of(pContext).colorScheme.error)
                      : vSmall,
                ),
              ],
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  key: const Key('gateway-edit'),
                  onPressed: () => _edit(vGateway),
                  child: ActionLabel(Icons.settings_input_antenna, vTexts.gatewayEdit),
                ),
                if (vGateway.isValid)
                  TextButton(
                    key: const Key('gateway-test'),
                    onPressed: _busy ? null : () => _test(vGateway),
                    child: ActionLabel(Icons.wifi_find, vTexts.gatewayTest),
                  ),
              ],
            ),
            if (_message case final vMessage?) Text(vMessage, key: const Key('gateway-message')),
          ],
        );
      },
    );
  }
}
