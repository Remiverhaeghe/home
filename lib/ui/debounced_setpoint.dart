import 'dart:async';

import 'package:flutter/material.dart';

/// Délai sans appui avant l'envoi d'une consigne.
const setpointDelay = Duration(milliseconds: 1500);

/// Délai des clims du compte Onecta : les appuis rapprochés ne font qu'un appel, ce qui épargne le
/// quota de requêtes du compte.
const onectaSetpointDelay = Duration(seconds: 2);

/// Consigne à boutons − et + : la valeur change tout de suite à l'écran, l'envoi n'a lieu qu'une
/// fois les appuis terminés (ou en quittant l'écran), pour un seul réglage par série d'appuis.
class DebouncedSetpoint extends StatefulWidget {
  const DebouncedSetpoint({
    super.key,
    required this.value,
    required this.onSend,
    required this.builder,
    this.step = 0.5,
    this.delay = setpointDelay,
  });

  /// Consigne connue de l'appareil.
  final double value;
  final void Function(double pValue) onSend;
  final double step;
  final Duration delay;

  /// Dessine la ligne à partir de la valeur montrée et des deux actions.
  final Widget Function(
    BuildContext pContext,
    double pShown,
    VoidCallback pLower,
    VoidCallback pRaise,
  )
  builder;

  @override
  State<DebouncedSetpoint> createState() => _DebouncedSetpointState();
}

class _DebouncedSetpointState extends State<DebouncedSetpoint> {
  double? _pending;
  Timer? _timer;

  void _change(double pDelta) {
    setState(() => _pending = (_pending ?? widget.value) + pDelta);
    _timer?.cancel();
    _timer = Timer(widget.delay, _send);
  }

  void _send() {
    _timer?.cancel();
    _timer = null;
    final vValue = _pending;
    _pending = null;
    if (vValue != null && vValue != widget.value) {
      widget.onSend(vValue);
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
      if (vValue != null && vValue != widget.value) {
        widget.onSend(vValue);
      }
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext pContext) => widget.builder(
    pContext,
    _pending ?? widget.value,
    () => _change(-widget.step),
    () => _change(widget.step),
  );
}
