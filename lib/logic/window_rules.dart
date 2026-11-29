/// Seuils de détection d'une fenêtre ouverte, réglables : chute de température, délai de la chute
/// et durée sous le niveau d'avant. Rangés dans `fenetres.json`.
library;

import 'dart:convert';

const defaultWindowDrop = 1.5;
const defaultWindowWithin = 20;
const defaultWindowMin = 30;

/// Bornes du réglage : au-delà, la détection ne veut plus rien dire.
const windowDropRange = (min: 0.5, max: 5.0);
const windowWithinRange = (min: 10, max: 60);
const windowMinRange = (min: 15, max: 120);

class WindowRules {
  const WindowRules({
    this.dropDegrees = defaultWindowDrop,
    this.withinMinutes = defaultWindowWithin,
    this.minMinutes = defaultWindowMin,
  });

  /// Chute minimale, en °C, entre un relevé et ceux des [withinMinutes] suivantes.
  final double dropDegrees;
  final int withinMinutes;

  /// Durée minimale sous le niveau d'avant la chute avant de parler de fenêtre ouverte.
  final int minMinutes;

  WindowRules copyWith({double? dropDegrees, int? withinMinutes, int? minMinutes}) => WindowRules(
    dropDegrees: dropDegrees ?? this.dropDegrees,
    withinMinutes: withinMinutes ?? this.withinMinutes,
    minMinutes: minMinutes ?? this.minMinutes,
  );

  @override
  // ignore: avoid_renaming_method_parameters
  bool operator ==(Object pOther) =>
      pOther is WindowRules &&
      pOther.dropDegrees == dropDegrees &&
      pOther.withinMinutes == withinMinutes &&
      pOther.minMinutes == minMinutes;

  @override
  int get hashCode => Object.hash(dropDegrees, withinMinutes, minMinutes);
}

/// Seuils en vigueur pour les écrans de l'appli ; le service d'arrière-plan relit le fichier.
WindowRules activeWindowRules = const WindowRules();

String windowRulesJson(WindowRules pRules) => const JsonEncoder.withIndent('  ').convert({
  'version': 1,
  'dropDegrees': pRules.dropDegrees,
  'withinMinutes': pRules.withinMinutes,
  'minMinutes': pRules.minMinutes,
});

/// Relit le fichier ; une valeur absente, fausse ou hors bornes reprend sa valeur de départ.
WindowRules parseWindowRules(String pText) {
  try {
    final vDecoded = jsonDecode(pText);
    if (vDecoded is! Map<String, Object?>) {
      return const WindowRules();
    }
    double? drop(Object? pValue) =>
        pValue is num && pValue >= windowDropRange.min && pValue <= windowDropRange.max
        ? pValue.toDouble()
        : null;
    int? whole(Object? pValue, ({int min, int max}) pRange) =>
        pValue is int && pValue >= pRange.min && pValue <= pRange.max ? pValue : null;

    return WindowRules(
      dropDegrees: drop(vDecoded['dropDegrees']) ?? defaultWindowDrop,
      withinMinutes: whole(vDecoded['withinMinutes'], windowWithinRange) ?? defaultWindowWithin,
      minMinutes: whole(vDecoded['minMinutes'], windowMinRange) ?? defaultWindowMin,
    );
  } on FormatException {
    return const WindowRules();
  }
}
