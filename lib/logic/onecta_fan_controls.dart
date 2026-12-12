/// Réglages de ventilation et de flux d'air qu'une unité Onecta annonce (`fanControl`), mode par
/// mode, et les commandes qui les changent. Seul ce que l'unité annonce comme modifiable est
/// proposé : une unité sans flux d'air horizontal n'en montre pas.
library;

import 'onecta.dart';

/// Un réglage à choix (mode de vitesse, sens du flux d'air).
class OnectaFanChoice {
  const OnectaFanChoice({required this.value, required this.values, required this.settable});

  final String value;

  /// Valeurs que l'unité accepte ; vide quand elle ne les donne pas.
  final List<String> values;
  final bool settable;

  OnectaFanChoice withValue(String pValue) =>
      OnectaFanChoice(value: pValue, values: values, settable: settable);
}

/// Niveau fixe de ventilation (1 à 5 sur les unités vues).
class OnectaFanLevel {
  const OnectaFanLevel({
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.settable,
  });

  final int value;
  final int min;
  final int max;
  final int step;
  final bool settable;

  OnectaFanLevel withValue(int pValue) =>
      OnectaFanLevel(value: pValue, min: min, max: max, step: step, settable: settable);
}

/// Ce qu'une unité propose dans un mode de fonctionnement.
class OnectaFanSettings {
  const OnectaFanSettings({this.speed, this.level, this.horizontal, this.vertical});

  final OnectaFanChoice? speed;
  final OnectaFanLevel? level;
  final OnectaFanChoice? horizontal;
  final OnectaFanChoice? vertical;

  /// Vrai quand au moins un réglage est modifiable.
  bool get any => [speed, horizontal, vertical].any((pChoice) => pChoice?.settable ?? false);

  OnectaFanSettings copyWith({String? speed, int? level, String? horizontal, String? vertical}) =>
      OnectaFanSettings(
        speed: speed == null ? this.speed : this.speed?.withValue(speed),
        level: level == null ? this.level : this.level?.withValue(level),
        horizontal: horizontal == null ? this.horizontal : this.horizontal?.withValue(horizontal),
        vertical: vertical == null ? this.vertical : this.vertical?.withValue(vertical),
      );
}

Map<String, dynamic>? _map(Object? pNode) => pNode is Map<String, dynamic> ? pNode : null;

OnectaFanChoice? _choice(Map<String, dynamic>? pNode) {
  final vValue = pNode?['value'];
  if (vValue is! String) {
    return null;
  }
  final vValues = pNode?['values'];

  return OnectaFanChoice(
    value: vValue,
    values: vValues is List
        ? [
            for (final vItem in vValues)
              if (vItem is String) vItem,
          ]
        : const [],
    settable: pNode?['settable'] == true,
  );
}

OnectaFanLevel? _level(Map<String, dynamic>? pNode) {
  final vValue = pNode?['value'];
  final vMin = pNode?['minValue'];
  final vMax = pNode?['maxValue'];
  if (vValue is! num || vMin is! num || vMax is! num || vMax <= vMin) {
    return null;
  }
  final vStep = pNode?['stepValue'];

  return OnectaFanLevel(
    value: vValue.round(),
    min: vMin.round(),
    max: vMax.round(),
    step: vStep is num && vStep >= 1 ? vStep.round() : 1,
    settable: pNode?['settable'] == true,
  );
}

/// Réglages annoncés par mode (clé : nom du mode dans l'API) ; vide sans `fanControl` lisible.
Map<String, OnectaFanSettings> onectaFanSettings(Object? pPoint) {
  final vModes = _map(_map(_map(_map(pPoint)?['fanControl'])?['value'])?['operationModes']);
  final rSettings = <String, OnectaFanSettings>{};
  if (vModes == null) {
    return rSettings;
  }
  for (final vEntry in vModes.entries) {
    final vMode = _map(vEntry.value);
    final vSpeed = _map(vMode?['fanSpeed']);
    final vDirection = _map(vMode?['fanDirection']);
    final vSettings = OnectaFanSettings(
      speed: _choice(_map(vSpeed?['currentMode'])),
      level: _level(_map(_map(vSpeed?['modes'])?['fixed'])),
      horizontal: _choice(
        _map(_map(vDirection?['horizontal'])?['currentMode']) ?? _map(vDirection?['horizontal']),
      ),
      vertical: _choice(
        _map(_map(vDirection?['vertical'])?['currentMode']) ?? _map(vDirection?['vertical']),
      ),
    );
    if (vSettings.speed != null ||
        vSettings.level != null ||
        vSettings.horizontal != null ||
        vSettings.vertical != null) {
      rSettings[vEntry.key] = vSettings;
    }
  }

  return rSettings;
}

OnectaCommand _fanCommand(Object pValue, OnectaMode pMode, String pPath) =>
    OnectaCommand('fanControl', {'value': pValue, 'path': '/operationModes/${pMode.api}/$pPath'});

/// Mode de vitesse : auto, silence ou fixe.
OnectaCommand onectaFanSpeedCommand(OnectaMode pMode, String pValue) =>
    _fanCommand(pValue, pMode, 'fanSpeed/currentMode');

/// Niveau du mode fixe.
OnectaCommand onectaFanLevelCommand(OnectaMode pMode, int pLevel) =>
    _fanCommand(pLevel, pMode, 'fanSpeed/modes/fixed');

/// Sens du flux d'air, horizontal ou vertical.
OnectaCommand onectaFanDirectionCommand(
  OnectaMode pMode,
  String pValue, {
  required bool pHorizontal,
}) => _fanCommand(
  pValue,
  pMode,
  'fanDirection/${pHorizontal ? 'horizontal' : 'vertical'}/currentMode',
);
