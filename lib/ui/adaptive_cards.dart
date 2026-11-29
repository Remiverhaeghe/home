import 'package:flutter/material.dart';

/// Largeur à partir de laquelle les cartes passent sur deux colonnes (tablette, téléphone couché).
const twoColumnsFrom = 720.0;

/// Des cartes l'une sous l'autre sur un téléphone, sur deux colonnes quand la place le permet.
class AdaptiveCards extends StatelessWidget {
  const AdaptiveCards({super.key, required this.children, this.gap = 12});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext pContext) => LayoutBuilder(
    builder: (pContext, pBox) {
      if (pBox.maxWidth < twoColumnsFrom) {
        return Column(
          children: [
            for (var vIndex = 0; vIndex < children.length; vIndex++) ...[
              if (vIndex > 0) SizedBox(height: gap),
              children[vIndex],
            ],
          ],
        );
      }
      final vWidth = (pBox.maxWidth - gap) / 2;

      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final vChild in children) SizedBox(width: vWidth, child: vChild)],
      );
    },
  );
}
