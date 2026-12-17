import 'package:flutter/material.dart';

import '../logic/heat_field.dart';

/// Forme d'un repère de légende, dessinée comme sur le graphique.
enum LegendMark { line, thinLine, underline, outline, block, ramp }

/// Un repère de légende : sa forme, sa couleur et un mot.
class LegendItem {
  const LegendItem(this.mark, this.label, {this.color});

  final LegendMark mark;
  final String label;

  /// Couleur du repère ; celle du texte par défaut. Sans effet pour la rampe des températures.
  final Color? color;
}

/// Légende en pastilles : chaque repère est dessiné tel qu'il apparaît sur le graphique, suivi d'un
/// mot, à la place d'une phrase à lire.
class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.items});

  final List<LegendItem> items;

  @override
  Widget build(BuildContext pContext) {
    final vTheme = Theme.of(pContext);
    final vStyle = vTheme.textTheme.labelSmall?.copyWith(
      color: vTheme.colorScheme.onSurfaceVariant,
    );

    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        for (final vItem in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _swatch(vItem, vItem.color ?? vTheme.colorScheme.onSurface),
              const SizedBox(width: 6),
              Text(vItem.label, style: vStyle),
            ],
          ),
      ],
    );
  }

  Widget _swatch(LegendItem pItem, Color pColor) => switch (pItem.mark) {
    LegendMark.line => _bar(pColor, 18, 4),
    LegendMark.thinLine => _bar(pColor, 18, 1.5),
    LegendMark.underline => SizedBox(
      width: 12,
      height: 12,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: pColor, width: 2)),
        ),
      ),
    ),
    LegendMark.outline => SizedBox(
      width: 12,
      height: 12,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border.all(color: pColor, width: 2)),
      ),
    ),
    LegendMark.block => _bar(pColor, 12, 12),
    LegendMark.ramp => SizedBox(
      width: 36,
      height: 10,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(2),
          gradient: LinearGradient(
            colors: [
              for (var vStep = 0; vStep <= 4; vStep++)
                Color(heatRampColor(heatRampMin + (heatRampMax - heatRampMin) * vStep / 4)),
            ],
          ),
        ),
      ),
    ),
  };

  static Widget _bar(Color pColor, double pWidth, double pHeight) => SizedBox(
    width: pWidth,
    height: pHeight,
    child: DecoratedBox(
      decoration: BoxDecoration(color: pColor, borderRadius: BorderRadius.circular(1)),
    ),
  );
}
