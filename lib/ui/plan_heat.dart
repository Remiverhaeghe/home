import 'package:flutter/material.dart';

/// Température la plus froide et la plus chaude de l'échelle de couleurs du plan, en °C.
const planHeatMin = 14.0;
const planHeatMax = 28.0;

/// Teinte d'une pièce selon sa température : bleu au froid, ambre au chaud (la palette de
/// l'appli : ambre pour la température).
Color planHeatColor(double pCelsius) {
  final vShare = ((pCelsius - planHeatMin) / (planHeatMax - planHeatMin)).clamp(0.0, 1.0);

  return Color.lerp(const Color(0xFF64B5F6), const Color(0xFFFFB300), vShare)!;
}

/// Légende de l'échelle : un dégradé du froid au chaud entre ses deux bornes.
class PlanHeatLegend extends StatelessWidget {
  const PlanHeatLegend({super.key, required this.format});

  /// Met une température en texte, dans l'unité choisie.
  final String Function(double pCelsius) format;

  @override
  Widget build(BuildContext pContext) {
    final vStyle = Theme.of(pContext).textTheme.bodySmall;

    return Row(
      children: [
        Text(format(planHeatMin), style: vStyle),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 10,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              gradient: LinearGradient(
                colors: [planHeatColor(planHeatMin), planHeatColor(planHeatMax)],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(format(planHeatMax), style: vStyle),
      ],
    );
  }
}
