import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/onecta.dart';
import '../state/onecta_controller.dart';

/// Délai sans appui avant l'envoi de la consigne : les appuis rapprochés ne font qu'un appel,
/// ce qui épargne le quota de requêtes du compte Onecta.
const onectaSetpointDelay = Duration(seconds: 2);

String _degrees(double pValue) =>
    pValue == pValue.roundToDouble() ? pValue.toStringAsFixed(0) : pValue.toStringAsFixed(1);

/// Consigne d'une clim : les boutons − et + changent une valeur affichée tout de suite, l'envoi
/// n'a lieu qu'une fois les appuis terminés (ou en quittant l'écran).
class OnectaSetpointRow extends StatefulWidget {
  const OnectaSetpointRow({
    super.key,
    required this.clim,
    required this.controller,
    this.delay = onectaSetpointDelay,
  });

  final OnectaClim clim;
  final OnectaController controller;
  final Duration delay;

  @override
  State<OnectaSetpointRow> createState() => _OnectaSetpointRowState();
}

class _OnectaSetpointRowState extends State<OnectaSetpointRow> {
  double? _pending;
  Timer? _timer;

  void _step(double pDelta) {
    final vClim = widget.clim;
    final vBase = _pending ?? vClim.setpoint;
    if (vBase == null) {
      return;
    }
    final vNext = vBase + pDelta;
    if (vNext < vClim.minSetpoint || vNext > vClim.maxSetpoint) {
      return;
    }
    setState(() => _pending = vNext);
    _timer?.cancel();
    _timer = Timer(widget.delay, _send);
  }

  void _send() {
    _timer?.cancel();
    _timer = null;
    final vValue = _pending;
    if (vValue == null) {
      return;
    }
    _pending = null;
    if (vValue != widget.clim.setpoint) {
      unawaited(widget.controller.setSetpoint(widget.clim, vValue));
    }
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    if (_timer?.isActive ?? false) {
      _timer!.cancel();
      final vValue = _pending;
      if (vValue != null && vValue != widget.clim.setpoint) {
        unawaited(widget.controller.setSetpoint(widget.clim, vValue));
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) {
    final vClim = widget.clim;
    final vShown = _pending ?? vClim.setpoint;
    if (vShown == null) {
      return const SizedBox.shrink();
    }

    return Row(
      children: [
        IconButton(
          key: Key('onecta-less-${vClim.key}'),
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: vClim.online && vShown - vClim.step >= vClim.minSetpoint
              ? () => _step(-vClim.step)
              : null,
        ),
        Expanded(
          child: Text(
            AppLocalizations.of(pContext).onectaSetpoint(_degrees(vShown)),
            textAlign: TextAlign.center,
          ),
        ),
        IconButton(
          key: Key('onecta-more-${vClim.key}'),
          icon: const Icon(Icons.add_circle_outline),
          onPressed: vClim.online && vShown + vClim.step <= vClim.maxSetpoint
              ? () => _step(vClim.step)
              : null,
        ),
      ],
    );
  }
}
