import 'lone_spike.dart';
import 'dart:convert';

import 'air_health.dart' show moldRiskHours;
import 'analysis.dart' show comfortHours;
import 'open_window.dart';
import 'plan.dart' show windowOpened;
import 'window_rules.dart';
import 'reading.dart';
import 'sensor_drift.dart';
import 'units.dart';

/// Ce qui mérite une notification.
enum AlertKind {
  frost,
  humidity,
  silent,
  stuck,
  ventilate,
  maintenance,
  airing,

  /// Chute brutale de température : fenêtre ouverte.
  window,

  /// Température restée basse plus de 30 minutes après une chute rapide : fenêtre restée ouverte.
  windowLeftOpen,

  /// Poêle ou clim en marche sans que la pièce se réchauffe.
  stoveNoEffect,
  acNoEffect,

  /// Clim qui ne répond plus sur le réseau.
  acUnreachable,

  /// Stock de pellets bientôt vide.
  stockLow,

  /// Capteur dont l'écart avec un voisin de sa pièce change avec le temps.
  drift,

  /// Pièce restée longtemps dans l'air humide, et qui l'est encore : risque de moisissure.
  mold,

  /// Le téléphone relais, resté à la maison, ne dépose plus ses relevés dans le dossier d'échange.
  relayPhoneSilent,

  /// Un Velux ou une porte reste ouvert pendant une absence, et l'utilisateur a demandé d'être
  /// prévenu (ou la fermeture automatique n'a pas pu se faire).
  relayOpenAway,
}

/// Gravité d'une alerte : elle décide du canal de notification et de ce qui passe la nuit.
enum AlertLevel { info, important, critical }

/// Le gel est critique (tuyaux, plantes), un capteur muet ou une humidité haute demandent une
/// action, un conseil d'aération ou un entretien se contentent d'informer.
AlertLevel defaultAlertLevel(AlertKind pKind) => switch (pKind) {
  AlertKind.frost => AlertLevel.critical,
  AlertKind.humidity ||
  AlertKind.silent ||
  AlertKind.stuck ||
  AlertKind.stoveNoEffect ||
  AlertKind.acNoEffect ||
  AlertKind.acUnreachable ||
  AlertKind.relayPhoneSilent ||
  AlertKind.relayOpenAway => AlertLevel.important,
  AlertKind.ventilate ||
  AlertKind.maintenance ||
  AlertKind.airing ||
  AlertKind.window ||
  AlertKind.drift ||
  AlertKind.mold ||
  AlertKind.stockLow => AlertLevel.info,
  AlertKind.windowLeftOpen => AlertLevel.important,
};

/// Niveau d'une alerte : celui choisi dans [pChosen], sinon celui de départ.
AlertLevel alertLevel(AlertKind pKind, [Map<AlertKind, AlertLevel> pChosen = const {}]) =>
    pChosen[pKind] ?? defaultAlertLevel(pKind);

/// Niveaux choisis, écrits `{"frost": "critical"}` ; seuls les écarts avec le départ sont gardés.
String alertLevelsJson(Map<AlertKind, AlertLevel> pChosen) => jsonEncode({
  for (final vEntry in pChosen.entries)
    if (vEntry.value != defaultAlertLevel(vEntry.key)) vEntry.key.name: vEntry.value.name,
});

/// Relit les niveaux choisis ; une entrée inconnue ou abîmée est ignorée.
Map<AlertKind, AlertLevel> parseAlertLevels(String pText) {
  final rLevels = <AlertKind, AlertLevel>{};
  try {
    for (final vEntry in (jsonDecode(pText) as Map<String, dynamic>).entries) {
      final vKind = AlertKind.values.where((pKind) => pKind.name == vEntry.key);
      final vLevel = AlertLevel.values.where((pLevel) => pLevel.name == vEntry.value);
      if (vKind.isNotEmpty && vLevel.isNotEmpty) {
        rLevels[vKind.first] = vLevel.first;
      }
    }
  } on Object {
    return rLevels;
  }

  return rLevels;
}

/// Seuils des alertes.
const frostAlertTemp = 5.0;
const humidityAlertLevel = 70.0;

/// Bornes du seuil d'humidité réglable, par pas de 1 %.
const humidityAlertMin = 55.0;
const humidityAlertMax = 85.0;

/// Un tour de relevé dure 5 minutes et le Bluetooth manque parfois quelques tours : une heure
/// sans relevé, pas moins, avant de dire qu'un capteur est muet.
const silentAfter = Duration(minutes: 60);

/// Un capteur qui répète exactement les mêmes valeurs depuis 6 heures, sur 12 relevés au moins,
/// est figé : pile faible ou capteur bloqué.
const stuckAfter = Duration(hours: 6);
const stuckMinReadings = 12;

/// Une douche ou une cuisson fait monter vite l'humidité : au moins [ventilateRise] points en
/// [ventilateWindow], pour une humidité qui dépasse déjà [ventilateFrom]. Ce sont des repères de
/// prudence, pas des mesures : ils servent à conseiller d'aérer, pas à diagnostiquer.
const ventilateWindow = Duration(minutes: 30);
const ventilateRise = 12.0;
const ventilateFrom = 60.0;

/// Au moins deux relevés écartés d'un quart d'heure, pour ne pas conclure sur du bruit.
const ventilateMinSpan = Duration(minutes: 15);

/// L'humidité vient-elle de monter vite, d'après les relevés des dernières [ventilateWindow] ?
bool isRisingFast(List<Reading> pReadings) {
  if (pReadings.length < 2) {
    return false;
  }
  final vLast = pReadings.last;
  if (vLast.humidity < ventilateFrom) {
    return false;
  }
  Reading? vLow;
  for (var vIndex = pReadings.length - 2; vIndex >= 0; vIndex--) {
    final vAge = vLast.at.difference(pReadings[vIndex].at);
    if (vAge > ventilateWindow) {
      break;
    }
    if (vAge >= ventilateMinSpan && (vLow == null || pReadings[vIndex].humidity < vLow.humidity)) {
      vLow = pReadings[vIndex];
    }
  }

  return vLow != null && vLast.humidity - vLow.humidity >= ventilateRise;
}

/// Seuils d'alerte propres à un capteur ; null : le seuil général.
class SensorLimits {
  const SensorLimits({this.frost, this.humidity});

  final double? frost;
  final double? humidity;
}

/// Les derniers relevés sont-ils identiques depuis [stuckAfter] ? Ne lit que la fin de la liste.
bool isStuck(List<Reading> pReadings) {
  if (pReadings.length < stuckMinReadings) {
    return false;
  }
  final vLast = pReadings.last;
  var vFirst = pReadings.length - 1;
  while (vFirst > 0 &&
      pReadings[vFirst - 1].temp == vLast.temp &&
      pReadings[vFirst - 1].humidity == vLast.humidity) {
    vFirst--;
  }

  return pReadings.length - vFirst >= stuckMinReadings &&
      vLast.at.difference(pReadings[vFirst].at) >= stuckAfter;
}

/// Une alerte sur un capteur. [value] est la mesure en cause, absente pour un capteur muet.
class SensorAlert {
  const SensorAlert({
    required this.sensorName,
    required this.kind,
    this.value,
    this.label,
    this.count = 1,
  });

  /// Nombre de capteurs ou d'appareils réunis dans cette alerte ; 1 pour une alerte ordinaire.
  final int count;

  final String sensorName;

  /// Nom donné au capteur (« Chambre des enfants »), pour les messages ; sans lui, c'est son
  /// identifiant. Il ne change pas la clé de l'alerte.
  final String? label;

  /// Ce que les messages disent du capteur.
  String get display => label ?? sensorName;

  SensorAlert withLabel(String? pLabel) =>
      SensorAlert(sensorName: sensorName, kind: kind, value: value, label: pLabel, count: count);
  final AlertKind kind;
  final double? value;

  /// Clé stable : une alerte déjà signalée n'est pas renvoyée tant qu'elle dure.
  String get key => '$sensorName|${kind.name}';
}

/// Heures passées à [pLevel] % d'humidité ou plus sur les 7 derniers jours, quand elles atteignent
/// [moldRiskHours] et que la dernière mesure est encore humide (à 5 points du seuil près) : le
/// risque tombe dès que la pièce a séché. Null sinon.
double? moldHoursOf(List<Reading> pReadings, DateTime pNow, double pLevel) {
  if (pReadings.isEmpty || pReadings.last.humidity < pLevel - 5) {
    return null;
  }
  final vFrom = pNow.subtract(const Duration(days: 7));
  final vHours = comfortHours(
    [
      for (final vReading in pReadings)
        if (vReading.at.isAfter(vFrom) && !vReading.at.isAfter(pNow)) vReading,
    ],
    pTempMin: -100,
    pTempMax: 100,
    pHumidityMin: pLevel,
    pHumidityMax: 100,
  ).comfortHours;

  return vHours >= moldRiskHours ? vHours : null;
}

/// Alertes à l'instant [pNow] : gel sous [frostAlertTemp], humidité au-dessus de
/// [pHumidityLevel] (70 % au départ, réglable), capteur sans relevé depuis [silentAfter], humidité qui
/// monte vite (conseil d'aérer, sauf pour les capteurs de [pOutdoor]). Un capteur sans aucun relevé
/// n'alerte pas : il n'a encore jamais parlé. Seuls les capteurs de [pWatched] (ceux que le service
/// d'arrière-plan suit) peuvent être muets : les autres ne donnent un relevé que quand on ouvre
/// l'appli. Sans [pWatched], tous les capteurs sont surveillés.
List<SensorAlert> evaluateAlerts(
  List<Sensor> pSensors,
  DateTime pNow, {
  Set<String>? pWatched,
  double pHumidityLevel = humidityAlertLevel,
  Set<String> pOutdoor = const {},
  Map<String, SensorLimits> pLimits = const {},
  WindowRules? pWindow,
  Map<String, String> pRooms = const {},
}) {
  final rAlerts = <SensorAlert>[];
  for (final vSensor in pSensors) {
    final vLast = vSensor.last;
    if (vLast == null) {
      continue;
    }
    final vSilent = pNow.difference(vLast.at) > silentAfter;
    if (vSilent && (pWatched == null || pWatched.contains(vSensor.name))) {
      rAlerts.add(SensorAlert(sensorName: vSensor.name, kind: AlertKind.silent));
    }
    if (vSilent) {
      // Une mesure ancienne ne dit rien du gel ni de l'humidité d'aujourd'hui
      continue;
    }
    if (isStuck(vSensor.readings)) {
      rAlerts.add(SensorAlert(sensorName: vSensor.name, kind: AlertKind.stuck));
    }
    if (!pOutdoor.contains(vSensor.name) && isRisingFast(vSensor.readings)) {
      rAlerts.add(
        SensorAlert(sensorName: vSensor.name, kind: AlertKind.ventilate, value: vLast.humidity),
      );
    }
    if (!pOutdoor.contains(vSensor.name) && windowOpened(vSensor, pNow)) {
      rAlerts.add(SensorAlert(sensorName: vSensor.name, kind: AlertKind.window, value: vLast.temp));
    }
    if (!pOutdoor.contains(vSensor.name) &&
        openWindows(
          vSensor.readings,
          pNow,
          pHours: 3,
          pRules: pWindow,
        ).any((pWindow) => pWindow.ongoing)) {
      rAlerts.add(
        SensorAlert(sensorName: vSensor.name, kind: AlertKind.windowLeftOpen, value: vLast.temp),
      );
    }
    final vLimits = pLimits[vSensor.name];
    if (isLoneSpike(vSensor.readings)) {
      // Un saut isolé n'alerte pas : il se confirme au relevé suivant, ou c'était une mesure absurde
      continue;
    }
    if (vLast.temp < (vLimits?.frost ?? frostAlertTemp)) {
      rAlerts.add(SensorAlert(sensorName: vSensor.name, kind: AlertKind.frost, value: vLast.temp));
    }
    final vMoldHours = moldHoursOf(vSensor.readings, pNow, pHumidityLevel);
    if (!pOutdoor.contains(vSensor.name) && vMoldHours != null) {
      rAlerts.add(SensorAlert(sensorName: vSensor.name, kind: AlertKind.mold, value: vMoldHours));
    }
    if (vLast.humidity > (vLimits?.humidity ?? pHumidityLevel)) {
      rAlerts.add(
        SensorAlert(sensorName: vSensor.name, kind: AlertKind.humidity, value: vLast.humidity),
      );
    }
  }

  // Un capteur muet n'a plus de période récente à comparer : pas de dérive pour lui
  final vQuiet = {
    for (final vSensor in pSensors)
      if (vSensor.last != null && pNow.difference(vSensor.last!.at) <= silentAfter) vSensor.name,
  };
  for (final vDrift in sensorDrifts(pSensors, pRooms, pNow)) {
    if (vQuiet.contains(vDrift.sensorName) &&
        !rAlerts.any((pAlert) => pAlert.key == '${vDrift.sensorName}|${AlertKind.drift.name}')) {
      rAlerts.add(SensorAlert(sensorName: vDrift.sensorName, kind: AlertKind.drift));
    }
  }

  return rAlerts;
}

/// Alertes de [pCurrent] pas encore signalées, d'après les clés déjà connues [pKnown].
List<SensorAlert> freshAlerts(List<SensorAlert> pCurrent, Set<String> pKnown) =>
    pCurrent.where((pAlert) => !pKnown.contains(pAlert.key)).toList();

/// Délai pendant lequel un capteur déjà signalé muet n'est pas signalé de nouveau. Un capteur en
/// limite de portée parle puis se tait : sans ce délai, chaque retour de silence est une alerte.
const silentRenotifyAfter = Duration(hours: 12);

/// Retire de [pFresh] les capteurs muets déjà signalés depuis moins de [silentRenotifyAfter]. [pSince]
/// garde l'heure du dernier signalement de chaque capteur ; il est mis à jour pour ceux qui passent.
List<SensorAlert> withoutRepeatedSilent(
  List<SensorAlert> pFresh,
  Map<String, DateTime> pSince,
  DateTime pNow,
) {
  final rKept = <SensorAlert>[];
  for (final vAlert in pFresh) {
    if (vAlert.kind == AlertKind.silent) {
      final vLast = pSince[vAlert.sensorName];
      if (vLast != null && pNow.difference(vLast) < silentRenotifyAfter) {
        continue;
      }
      pSince[vAlert.sensorName] = pNow;
    }
    rKept.add(vAlert);
  }

  return rKept;
}

/// Une phrase pour la notification du service : « Gel : Salon (3,0 °C) · Humidité : Bain (74 %) ».
/// Vide quand il n'y a aucune alerte. La température suit [pUnits] quand l'appelant les connaît
/// (écrans) ; sans elles, en °C (service d'arrière-plan, qui ne lit pas les réglages d'affichage).
String alertSummary(List<SensorAlert> pAlerts, {Units? pUnits}) => pAlerts
    .map(
      (pAlert) => switch (pAlert.kind) {
        AlertKind.frost =>
          'Gel : ${pAlert.display} (${(pUnits ?? Units()).temp(pAlert.value ?? 0)})',
        AlertKind.humidity => 'Humidité : ${pAlert.display} (${(pAlert.value ?? 0).round()} %)',
        AlertKind.silent when pAlert.count > 1 => '${pAlert.count} capteurs muets',
        AlertKind.stuck when pAlert.count > 1 => '${pAlert.count} capteurs figés',
        AlertKind.acUnreachable when pAlert.count > 1 => '${pAlert.count} clims injoignables',
        AlertKind.silent => 'Capteur muet : ${pAlert.display}',
        AlertKind.stuck => 'Capteur figé : ${pAlert.display}',
        AlertKind.ventilate => 'Aérer : ${pAlert.display}',
        AlertKind.maintenance => 'Entretien : ${pAlert.display}',
        AlertKind.airing => 'Aération terminée',
        AlertKind.window => 'Fenêtre ouverte ? : ${pAlert.display}',
        AlertKind.stoveNoEffect => 'Poêle sans effet : ${pAlert.display}',
        AlertKind.acNoEffect => 'Clim sans effet : ${pAlert.display}',
        AlertKind.acUnreachable => 'Clim injoignable : ${pAlert.display}',
        AlertKind.windowLeftOpen => 'Fenêtre restée ouverte ? : ${pAlert.display}',
        AlertKind.stockLow => 'Pellets bientôt épuisés',
        AlertKind.drift => 'Dérive : ${pAlert.display}',
        AlertKind.mold => 'Risque de moisissure : ${pAlert.display}',
        AlertKind.relayPhoneSilent =>
          'Téléphone relais muet depuis ${(pAlert.value ?? 0).round()} h',
        AlertKind.relayOpenAway => 'Ouvert pendant l\'absence : ${pAlert.display}',
      },
    )
    .join(' · ');

/// Alertes de même cause qui se produisent ensemble : à partir de [groupFrom] capteurs muets,
/// figés ou clims injoignables en même temps, la cause est le plus souvent une seule (Bluetooth
/// coupé, box éteinte), pas autant de pannes. Elles sont réunies en une alerte par sorte ; les
/// autres alertes, et les groupes plus petits, restent telles quelles.
const groupFrom = 3;

/// Sortes d'alertes qui peuvent être réunies.
const groupableKinds = {AlertKind.silent, AlertKind.stuck, AlertKind.acUnreachable};

List<SensorAlert> groupAlerts(List<SensorAlert> pAlerts, {int pFrom = groupFrom}) {
  final vCounts = <AlertKind, int>{};
  for (final vAlert in pAlerts) {
    if (groupableKinds.contains(vAlert.kind)) {
      vCounts[vAlert.kind] = (vCounts[vAlert.kind] ?? 0) + 1;
    }
  }
  final rGrouped = <SensorAlert>[];
  final vDone = <AlertKind>{};
  for (final vAlert in pAlerts) {
    final vCount = vCounts[vAlert.kind] ?? 0;
    if (!groupableKinds.contains(vAlert.kind) || vCount < pFrom) {
      rGrouped.add(vAlert);
    } else if (vDone.add(vAlert.kind)) {
      rGrouped.add(SensorAlert(sensorName: '*', kind: vAlert.kind, count: vCount));
    }
  }

  return rGrouped;
}
