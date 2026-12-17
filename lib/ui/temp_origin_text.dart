import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/plan_devices.dart';
import '../logic/temp_origin.dart';

/// D'où vient la température d'un appareil et de quand elle date : « TP357S · 4 min »,
/// « clim · 1 h » ; null quand la source n'est pas connue.
String? tempOriginText(AppLocalizations pTexts, PlanDeviceInfo pInfo, DateTime pNow) {
  final vSource = switch (pInfo.tempSource) {
    TempSource.sensor => pInfo.tempModel ?? pTexts.tempFromSensor,
    TempSource.climProbe => pTexts.tempFromClim,
    TempSource.stove => pTexts.tempFromStove,
    null => null,
  };
  if (vSource == null) {
    return null;
  }
  final vAt = pInfo.tempAt;
  if (vAt == null) {
    return vSource;
  }

  return pTexts.tempOrigin(vSource, tempAgeText(pTexts, vAt, pNow));
}

/// Âge court d'une mesure : « 4 min », « 2 h », « 3 j ».
String tempAgeText(AppLocalizations pTexts, DateTime pAt, DateTime pNow) {
  final vAge = measureAge(pAt, pNow);

  return switch (vAge.unit) {
    AgeUnit.minutes => pTexts.tempAgeMinutes(vAge.value),
    AgeUnit.hours => pTexts.tempAgeHours(vAge.value),
    AgeUnit.days => pTexts.tempAgeDays(vAge.value),
  };
}

/// Icône de la source d'une mesure : capteur, sonde de clim ou poêle.
IconData tempSourceIcon(TempSource pSource) => switch (pSource) {
  TempSource.sensor => Icons.sensors,
  TempSource.climProbe => Icons.ac_unit,
  TempSource.stove => Icons.local_fire_department,
};

/// Température d'un appareil en une ligne courte : la valeur, l'icône de sa source et son âge, l'âge
/// en couleur d'alerte quand la mesure est vieille. Le lecteur d'écran lit la phrase entière.
class TempOriginLine extends StatelessWidget {
  const TempOriginLine({super.key, required this.info, required this.temp, required this.now});

  final PlanDeviceInfo info;

  /// Température déjà écrite dans l'unité choisie.
  final String temp;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vStyle = vTheme.textTheme.bodySmall;
    final vSource = info.tempSource;
    final vAt = info.tempAt;
    final vOrigin = tempOriginText(vTexts, info, now);

    return Semantics(
      label: vOrigin == null ? temp : '$temp, $vOrigin',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(temp, style: vStyle),
          if (vSource != null) ...[
            const SizedBox(width: 6),
            Icon(tempSourceIcon(vSource), size: 14, color: vTheme.colorScheme.onSurfaceVariant),
          ],
          if (vAt != null) ...[
            const SizedBox(width: 4),
            Text(
              tempAgeText(vTexts, vAt, now),
              key: const Key('temp-origin-age'),
              style: vStyle?.copyWith(
                color: isStaleMeasure(vAt, now)
                    ? vTheme.colorScheme.error
                    : vTheme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
