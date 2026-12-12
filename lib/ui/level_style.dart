import 'package:flutter/material.dart';

import '../logic/house_health.dart';
import 'theme.dart';

/// Les quatre états qu'un écran peut montrer. Une seule table d'icônes et de couleurs sert à toute
/// l'appli : un même état ne change pas d'allure d'un écran à l'autre.
enum StateLevel {
  /// Tout va bien.
  ok,

  /// À surveiller, rien d'urgent.
  watch,

  /// Alerte ou panne.
  alert,

  /// Muet, hors ligne ou inconnu : on ne sait rien de l'état.
  off,
}

/// Icône et couleur d'un état.
typedef LevelStyle = ({IconData icon, Color color});

/// Allure d'un état dans le thème en cours : vert, orange, rouge, et le gris du texte désactivé.
LevelStyle levelStyle(BuildContext pContext, StateLevel pLevel) {
  final vColors = HomeColors.of(pContext);
  final vTheme = Theme.of(pContext);

  return switch (pLevel) {
    StateLevel.ok => (icon: Icons.check_circle_outline, color: vColors.good),
    StateLevel.watch => (icon: Icons.warning_amber_outlined, color: vColors.warning),
    StateLevel.alert => (icon: Icons.error_outline, color: vTheme.colorScheme.error),
    StateLevel.off => (icon: Icons.sensors_off_outlined, color: vTheme.disabledColor),
  };
}

/// Niveau d'un résumé de santé (relevés, sauvegardes) dans la table commune.
StateLevel levelOfHealth(HealthLevel pLevel) => switch (pLevel) {
  HealthLevel.ok => StateLevel.ok,
  HealthLevel.warn => StateLevel.watch,
  HealthLevel.bad => StateLevel.alert,
};
