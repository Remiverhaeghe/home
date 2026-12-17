/// D'où vient une température affichée et de quand elle date : capteur ThermoPro (avec son modèle),
/// sonde de la clim ou poêle. L'écran s'en sert pour dire « TP357S · il y a 4 min » à côté de la
/// valeur, pour qu'on sache ce qu'on lit.
library;

/// Source d'une mesure de température.
enum TempSource { sensor, climProbe, stove }

/// Modèle d'un capteur d'après son nom Bluetooth (« TP357S (5D8A) », « TP357S-B5D0 », « TP359 ») ;
/// null pour un nom qui ne le dit pas (capteur renommé, autre marque).
String? sensorModel(String pName) => RegExp(
  r'^(TP\d{3}[A-Z]?)\b',
  caseSensitive: false,
).firstMatch(pName.trim())?.group(1)?.toUpperCase();

/// Âge d'une mesure, arrondi pour l'affichage : minutes sous 90 min, heures sous 48 h, puis jours.
/// Une mesure datée dans le futur (horloge recalée) compte pour maintenant.
({int value, AgeUnit unit}) measureAge(DateTime pAt, DateTime pNow) {
  final vMinutes = pNow.difference(pAt).inMinutes;
  if (vMinutes < 90) {
    return (value: vMinutes < 0 ? 0 : vMinutes, unit: AgeUnit.minutes);
  }
  if (vMinutes < 48 * 60) {
    return (value: vMinutes ~/ 60, unit: AgeUnit.hours);
  }

  return (value: vMinutes ~/ (24 * 60), unit: AgeUnit.days);
}

enum AgeUnit { minutes, hours, days }

/// Âge à partir duquel une mesure affichée est vieille : l'écran la marque pour qu'on ne s'y fie pas.
const staleMeasureAge = Duration(minutes: 30);

/// Dit si une mesure prise à [pAt] est trop vieille pour qu'on s'y fie à [pNow].
bool isStaleMeasure(DateTime pAt, DateTime pNow) => pNow.difference(pAt) >= staleMeasureAge;

/// Écart au-delà duquel l'accueil relit les sondes des clims du compte Daikin en revenant dans
/// l'appli : 15 min, soit au pire une centaine de lectures par jour sur les 200 permises.
const probeReadAge = Duration(minutes: 15);

/// Dit si les sondes, lues pour la dernière fois à [pLast] (null : jamais), sont à relire à [pNow].
bool probesNeedRead(DateTime? pLast, DateTime pNow) =>
    pLast == null || pNow.difference(pLast) >= probeReadAge;
