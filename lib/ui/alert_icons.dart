import 'package:flutter/material.dart';

import '../logic/alerts.dart';

/// Icône de chaque sorte d'alerte, pour reconnaître l'alerte avant de lire la ligne.
IconData alertKindIcon(AlertKind pKind) => switch (pKind) {
  AlertKind.frost => Icons.ac_unit,
  AlertKind.humidity => Icons.water_drop,
  AlertKind.silent => Icons.sensors_off,
  AlertKind.stuck => Icons.pause_circle_outline,
  AlertKind.ventilate => Icons.air,
  AlertKind.maintenance => Icons.build_outlined,
  AlertKind.airing => Icons.timer_outlined,
  AlertKind.window || AlertKind.windowLeftOpen => Icons.window,
  AlertKind.stoveNoEffect => Icons.fireplace,
  AlertKind.acNoEffect => Icons.mode_fan_off,
  AlertKind.acUnreachable => Icons.wifi_off,
  AlertKind.stockLow => Icons.inventory_2_outlined,
  AlertKind.drift => Icons.trending_flat,
  AlertKind.mold => Icons.blur_on,
  AlertKind.relayPhoneSilent => Icons.phonelink_erase,
  AlertKind.relayOpenAway => Icons.door_front_door_outlined,
};
