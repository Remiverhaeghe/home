import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/outdoor_now.dart';

/// Icône du ciel ; la nuit, un ciel dégagé devient une lune.
IconData skyIcon(SkyKind pSky, {required bool pDay}) => switch (pSky) {
  SkyKind.clear => pDay ? Icons.wb_sunny : Icons.nightlight_round,
  SkyKind.partly => pDay ? Icons.wb_cloudy : Icons.cloud_queue,
  SkyKind.cloudy => Icons.cloud,
  SkyKind.fog => Icons.foggy,
  SkyKind.drizzle => Icons.grain,
  SkyKind.rain => Icons.water_drop,
  SkyKind.snow => Icons.cloudy_snowing,
  SkyKind.thunder => Icons.thunderstorm,
};

/// Couleur de l'icône du ciel : jaune pour le soleil, bleu pour l'eau, gris pour les nuages.
Color skyColor(SkyKind pSky, {required bool pDay}) => switch (pSky) {
  SkyKind.clear => pDay ? const Color(0xFFFFB300) : const Color(0xFFB0BEE0),
  SkyKind.partly => pDay ? const Color(0xFFFFB300) : const Color(0xFF90A4C8),
  SkyKind.cloudy => const Color(0xFF90A4AE),
  SkyKind.fog => const Color(0xFFB0BEC5),
  SkyKind.drizzle || SkyKind.rain => const Color(0xFF42A5F5),
  SkyKind.snow => const Color(0xFF81D4FA),
  SkyKind.thunder => const Color(0xFFFFCA28),
};

String skyLabel(AppLocalizations pTexts, SkyKind pSky) => switch (pSky) {
  SkyKind.clear => pTexts.dashSkyClear,
  SkyKind.partly => pTexts.dashSkyPartly,
  SkyKind.cloudy => pTexts.dashSkyCloudy,
  SkyKind.fog => pTexts.dashSkyFog,
  SkyKind.drizzle => pTexts.dashSkyDrizzle,
  SkyKind.rain => pTexts.dashSkyRain,
  SkyKind.snow => pTexts.dashSkySnow,
  SkyKind.thunder => pTexts.dashSkyThunder,
};

