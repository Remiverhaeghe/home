import 'package:flutter/material.dart';

/// Une graduation : [position] va de 0 (bas du tracé) à 1 (haut).
class AxisLabel {
  const AxisLabel(this.position, this.text, {this.color});

  final double position;
  final String text;
  final Color? color;
}

/// Graduations d'un axe vertical : le plus bas, le milieu et le plus haut. Une courbe plate n'a
/// qu'une graduation, au milieu. [pBottom] et [pTop] sont les positions des extrêmes dans le tracé.
List<AxisLabel> scaleLabels({
  required double pMin,
  required double pMax,
  required String Function(double pValue) pFormat,
  Color? pColor,
  double pBottom = 0.1,
  double pTop = 0.9,
}) {
  if (pMax == pMin) {
    return [AxisLabel(0.5, pFormat(pMin), color: pColor)];
  }

  return [
    AxisLabel(pTop, pFormat(pMax), color: pColor),
    AxisLabel((pBottom + pTop) / 2, pFormat((pMin + pMax) / 2), color: pColor),
    AxisLabel(pBottom, pFormat(pMin), color: pColor),
  ];
}

/// Un tracé entouré de graduations en texte : valeurs avec leur unité à gauche (et à droite pour
/// une seconde grandeur), repères de date ou d'heure en dessous.
class AxisFrame extends StatelessWidget {
  const AxisFrame({
    super.key,
    required this.height,
    required this.child,
    this.left = const [],
    this.right = const [],
    this.bottom = const [],
    this.leftWidth = 58,
    this.rightWidth = 44,
  });

  final double height;
  final Widget child;
  final List<AxisLabel> left;
  final List<AxisLabel> right;
  final List<String> bottom;
  final double leftWidth;
  final double rightWidth;

  Widget _side(BuildContext pContext, List<AxisLabel> pLabels, double pWidth, TextAlign pAlign) {
    final vStyle = Theme.of(pContext).textTheme.labelSmall;

    // Les valeurs de l'axe sont décoratives pour un lecteur d'écran : le tracé a son libellé
    return ExcludeSemantics(
      child: SizedBox(
        width: pWidth,
        height: height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final vLabel in pLabels)
              Positioned(
                left: 0,
                right: 0,
                top: height * (1 - vLabel.position) - 7,
                child: Text(
                  vLabel.text,
                  textAlign: pAlign,
                  maxLines: 1,
                  softWrap: false,
                  style: vStyle?.copyWith(color: vLabel.color),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext pContext) {
    final vLeft = left.isEmpty ? 0.0 : leftWidth + 4;
    final vRight = right.isEmpty ? 0.0 : rightWidth + 4;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (left.isNotEmpty) ...[
                _side(pContext, left, leftWidth, TextAlign.right),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: SizedBox(height: height, child: child),
              ),
              if (right.isNotEmpty) ...[
                const SizedBox(width: 4),
                _side(pContext, right, rightWidth, TextAlign.left),
              ],
            ],
          ),
        ),
        if (bottom.isNotEmpty)
          ExcludeSemantics(
            child: Padding(
              padding: EdgeInsets.only(left: vLeft, right: vRight),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final vText in bottom)
                    Flexible(
                      child: Text(
                        vText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(pContext).textTheme.labelSmall,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
