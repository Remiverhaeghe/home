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
