import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/room_ceiling.dart';
import 'action_label.dart';

/// Texte d'un plafond pour la feuille de la pièce : sa hauteur, plat ou en rampant.
String ceilingText(BuildContext pContext, RoomCeiling? pCeiling) {
  final vTexts = AppLocalizations.of(pContext);
  if (pCeiling == null) {
    return vTexts.housePlanCeilingNone;
  }
  final vNumber = NumberFormat('0.##', Localizations.localeOf(pContext).toString());

  return pCeiling.isSloped
      ? vTexts.housePlanCeilingSlope(vNumber.format(pCeiling.low!), vNumber.format(pCeiling.high))
      : vTexts.housePlanCeilingFlat(vNumber.format(pCeiling.high));
}

/// Plafond d'une pièce : hauteur au plus haut et, pour un rampant, le mur bas et sa hauteur.
/// Rend null si on renonce, `(ceiling: null)` si on retire le plafond saisi.
Future<({RoomCeiling? ceiling})?> showCeilingDialog(BuildContext pContext, RoomCeiling? pCurrent) =>
    showDialog<({RoomCeiling? ceiling})>(
      context: pContext,
      builder: (_) => _CeilingDialog(current: pCurrent),
    );

class _CeilingDialog extends StatefulWidget {
  const _CeilingDialog({required this.current});

  final RoomCeiling? current;

  @override
  State<_CeilingDialog> createState() => _CeilingDialogState();
}

class _CeilingDialogState extends State<_CeilingDialog> {
  static String _text(double? pValue) =>
      pValue == null ? '' : NumberFormat('0.##', 'fr').format(pValue);

  late final _high = TextEditingController(text: _text(widget.current?.high ?? 2.5));
  late final _low = TextEditingController(text: _text(widget.current?.low));
  late CeilingSide? _side = widget.current?.isSloped ?? false ? widget.current!.lowSide : null;

  @override
  void dispose() {
    _high.dispose();
    _low.dispose();
    super.dispose();
  }

  RoomCeiling? get _choice {
    final vHigh = parseCeilingHeight(_high.text);
    if (vHigh == null) {
      return null;
    }
    if (_side == null) {
      return RoomCeiling(high: vHigh);
    }
    final vLow = parseCeilingHeight(_low.text);

    return vLow == null || vLow >= vHigh
        ? null
        : RoomCeiling(high: vHigh, low: vLow, lowSide: _side);
  }

  String _sideName(AppLocalizations pTexts, CeilingSide pSide) => switch (pSide) {
    CeilingSide.left => pTexts.housePlanCeilingLeft,
    CeilingSide.right => pTexts.housePlanCeilingRight,
    CeilingSide.top => pTexts.housePlanCeilingTop,
    CeilingSide.bottom => pTexts.housePlanCeilingBottom,
  };

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.housePlanCeiling),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('plan-ceiling-high'),
              controller: _high,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: vTexts.housePlanCeilingHigh),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<CeilingSide?>(
              key: const Key('plan-ceiling-side'),
              initialValue: _side,
              decoration: InputDecoration(labelText: vTexts.housePlanCeilingSide),
              items: [
                DropdownMenuItem(value: null, child: Text(vTexts.housePlanCeilingNoSlope)),
                for (final vSide in CeilingSide.values)
                  DropdownMenuItem(value: vSide, child: Text(_sideName(vTexts, vSide))),
              ],
              onChanged: (pSide) => setState(() => _side = pSide),
            ),
            if (_side != null) ...[
              const SizedBox(height: 8),
              TextField(
                key: const Key('plan-ceiling-low'),
                controller: _low,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: vTexts.housePlanCeilingLow),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        if (widget.current != null)
          TextButton(
            key: const Key('plan-ceiling-clear'),
            onPressed: () => Navigator.pop(pContext, (ceiling: null)),
            child: ActionLabel(Icons.delete_outline, vTexts.housePlanCeilingClear),
          ),
        FilledButton(
          key: const Key('plan-dialog-save'),
          onPressed: _choice == null ? null : () => Navigator.pop(pContext, (ceiling: _choice)),
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
