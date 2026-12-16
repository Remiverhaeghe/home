import '../l10n/gen/app_localizations.dart';
import '../logic/plan_devices.dart';
import '../logic/temp_origin.dart';

/// D'où vient la température d'un appareil et de quand elle date : « TP357S · il y a 4 min »,
/// « sonde de la clim · il y a 1 h » ; null quand la source n'est pas connue.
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
  final vAge = measureAge(vAt, pNow);

  return pTexts.tempOrigin(vSource, switch (vAge.unit) {
    AgeUnit.minutes => pTexts.tempAgeMinutes(vAge.value),
    AgeUnit.hours => pTexts.tempAgeHours(vAge.value),
    AgeUnit.days => pTexts.tempAgeDays(vAge.value),
  });
}
