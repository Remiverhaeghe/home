import 'package:flutter/material.dart';

import '../logic/home_tone.dart';

/// Le fond de l'accueil, teinté selon l'état de la maison : bleu quand elle est fraîche, ambre
/// quand elle est chaude, rouge quand une alerte est en cours. Une maison au confort, ou sans
/// relevé, garde le fond du thème. La teinte reste discrète : elle ne gêne pas la lecture.
Color homeBackground(ColorScheme pScheme, HomeTone pTone) {
  final vTint = switch (pTone) {
    HomeTone.alert => const Color(0xFFD64545),
    HomeTone.cold => const Color(0xFF2B6CB0),
    HomeTone.warm => const Color(0xFFCE6E2E),
    HomeTone.comfort || HomeTone.unknown => null,
  };
  if (vTint == null) {
    return pScheme.surface;
  }
  final vAlpha = pScheme.brightness == Brightness.dark ? 0.14 : 0.08;

  return Color.alphaBlend(vTint.withValues(alpha: vAlpha), pScheme.surface);
}
