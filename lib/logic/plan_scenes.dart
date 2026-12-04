/// Scènes d'une pièce du plan : un nom, marche ou arrêt, et une consigne facultative. Elles
/// rangent des réglages que les commandes de groupe savent déjà passer.
library;

/// Nombre de scènes qu'une pièce peut garder.
const maxScenesPerRoom = 6;

/// Bornes de la consigne d'une scène, les mêmes que celles des règles d'humidité.
const sceneSetpointMin = 10.0;
const sceneSetpointMax = 32.0;

class PlanScene {
  const PlanScene({required this.name, required this.on, this.setpoint, this.at});

  final String name;

  /// Marche (clims allumées) ou arrêt (clims et poêle éteints).
  final bool on;

  /// Consigne des clims ; sans objet quand la scène éteint.
  final double? setpoint;

  /// Heure fixe de la scène, en minutes depuis minuit ; null pour une scène qu'on lance à la main.
  final int? at;

  /// Heure fixe écrite « 06:30 » ; null sans heure.
  String? get atLabel => at == null
      ? null
      : '${(at! ~/ 60).toString().padLeft(2, '0')}:${(at! % 60).toString().padLeft(2, '0')}';

  /// La scène telle qu'on la range : nom sans espaces autour, consigne ramenée au demi-degré dans
  /// les bornes, aucune consigne pour une scène qui éteint. Null quand le nom est vide.
  PlanScene? normalized() {
    final vName = name.trim();
    if (vName.isEmpty) {
      return null;
    }
    final vTarget = on && setpoint != null
        ? ((setpoint!.clamp(sceneSetpointMin, sceneSetpointMax)) * 2).round() / 2
        : null;

    return PlanScene(
      name: vName,
      on: on,
      setpoint: vTarget,
      at: at?.clamp(0, 24 * 60 - 1),
    );
  }
}

List<Map<String, Object?>> scenesJson(List<PlanScene> pScenes) => [
  for (final vScene in pScenes)
    {
      'name': vScene.name,
      'on': vScene.on,
      if (vScene.setpoint != null) 'setpoint': vScene.setpoint,
      if (vScene.at != null) 'at': vScene.at,
    },
];

/// Relit les scènes d'une pièce : une entrée abîmée, sans nom ou en double est ignorée, et le
/// nombre est limité à [maxScenesPerRoom].
List<PlanScene> parseScenes(Object? pRaw) {
  final rScenes = <PlanScene>[];
  if (pRaw is! List) {
    return rScenes;
  }
  for (final vRaw in pRaw) {
    if (vRaw is! Map<String, dynamic> || vRaw['name'] is! String || vRaw['on'] is! bool) {
      continue;
    }
    final vScene = PlanScene(
      name: vRaw['name'] as String,
      on: vRaw['on'] as bool,
      setpoint: vRaw['setpoint'] is num ? (vRaw['setpoint'] as num).toDouble() : null,
      at: vRaw['at'] is int ? vRaw['at'] as int : null,
    ).normalized();
    if (vScene == null ||
        rScenes.length >= maxScenesPerRoom ||
        rScenes.any((pOther) => pOther.name.toLowerCase() == vScene.name.toLowerCase())) {
      continue;
    }
    rScenes.add(vScene);
  }

  return rScenes;
}
