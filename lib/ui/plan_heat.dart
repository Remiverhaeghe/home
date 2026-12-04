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

/// Ce que la couleur des pièces du plan montre.
enum PlanTint { none, temperature, humidity }

/// Bornes de l'échelle d'humidité, en %.
const planHumidityMin = 30.0;
const planHumidityMax = 70.0;

/// Teinte d'une pièce selon l'humidité : sable au sec, bleu à l'humide.
Color planHumidityColor(double pPercent) {
  final vShare = ((pPercent - planHumidityMin) / (planHumidityMax - planHumidityMin)).clamp(
    0.0,
    1.0,
  );

  return Color.lerp(const Color(0xFFFFE0B2), const Color(0xFF1E88E5), vShare)!;
}

/// Couleur d'une valeur de pièce pour le mode choisi.
Color planTintColor(PlanTint pTint, double pValue) =>
    pTint == PlanTint.humidity ? planHumidityColor(pValue) : planHeatColor(pValue);

/// Légende de l'échelle : un dégradé entre les deux bornes du mode choisi.
class PlanHeatLegend extends StatelessWidget {
  const PlanHeatLegend({super.key, required this.format, this.tint = PlanTint.temperature});

  final PlanTint tint;

  /// Met une valeur en texte : température dans l'unité choisie, ou humidité en %.
  final String Function(double pValue) format;

  @override
  Widget build(BuildContext pContext) {
    final vStyle = Theme.of(pContext).textTheme.bodySmall;
    final vHumidity = tint == PlanTint.humidity;
    final vMin = vHumidity ? planHumidityMin : planHeatMin;
    final vMax = vHumidity ? planHumidityMax : planHeatMax;

    return Row(
      children: [
        Text(format(vMin), style: vStyle),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 10,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              gradient: LinearGradient(
                colors: [planTintColor(tint, vMin), planTintColor(tint, vMax)],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(format(vMax), style: vStyle),
      ],
    );
  }
}
