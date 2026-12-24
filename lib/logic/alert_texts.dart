/// Phrases des alertes et des avis du relevé (titres, résumés, boutons, relevé interrompu,
/// capteurs muets), en français et en anglais. Le service d'arrière-plan n'a pas de contexte
/// d'écran : ces textes restent en Dart pur, choisis d'après la langue de l'apparence, comme
/// [NoticeTexts]. Les lignes du journal, elles, restent en français.
library;

import 'alerts.dart';
import 'read_outage.dart';
import 'units.dart';

abstract class AlertTexts {
  const AlertTexts();

  /// Textes de la langue demandée ; le français reste celui de départ.
  factory AlertTexts.of(String pLanguage) =>
      pLanguage == 'en' ? const EnglishAlertTexts() : const FrenchAlertTexts();

  /// Titre court de la notification d'une alerte.
  String title(AlertKind pKind);

  /// Une ligne de résumé : « Gel : Salon (3,0 °C) ».
  String line(SensorAlert pAlert, Units pUnits);

  /// Titre de la notification du service quand une alerte sonne.
  String get serviceTitle;

  String get acOffButton;
  String get awayButton;
  String get backButton;
  String get airingButton;

  /// Durée courte : « 45 min », « 2 h 05 », « 1 j 3 h ».
  String duration(Duration pFor) {
    final vMinutes = pFor.inMinutes;
    if (vMinutes < 60) {
      return '$vMinutes min';
    }
    if (vMinutes < 24 * 60) {
      final vRest = vMinutes % 60;

      return '${vMinutes ~/ 60} h${vRest == 0 ? '' : ' ${vRest.toString().padLeft(2, '0')}'}';
    }
    final vHours = (vMinutes % (24 * 60)) ~/ 60;

    return '${vMinutes ~/ (24 * 60)} $dayUnit${vHours == 0 ? '' : ' $vHours h'}';
  }

  String get dayUnit;

  String cause(ReadCause pCause);
  String get bluetoothOffTitle;
  String bluetoothOffBody(String pFor);
  String outageTitle(String pFor);
  String outageBody(String pCause);

  String silentTitle(int pCount);
  String silentBody(String pList);
  String lastRead(String pHour, String pMinute);
}

class FrenchAlertTexts extends AlertTexts {
  const FrenchAlertTexts();

  @override
  String title(AlertKind pKind) => switch (pKind) {
    AlertKind.frost => 'Risque de gel',
    AlertKind.humidity => 'Humidité haute',
    AlertKind.silent => 'Capteur muet',
    AlertKind.stuck => 'Capteur figé',
    AlertKind.ventilate => 'Aération conseillée',
    AlertKind.maintenance => 'Entretien à faire',
    AlertKind.airing => 'Aération terminée',
    AlertKind.window => 'Fenêtre ouverte ?',
    AlertKind.stoveNoEffect => 'Poêle sans effet',
    AlertKind.acNoEffect => 'Clim sans effet',
    AlertKind.acUnreachable => 'Clim injoignable',
    AlertKind.windowLeftOpen => 'Fenêtre restée ouverte ?',
    AlertKind.stockLow => 'Pellets bientôt épuisés',
    AlertKind.drift => 'Capteur qui dérive',
    AlertKind.mold => 'Risque de moisissure',
    AlertKind.relayPhoneSilent => 'Téléphone relais muet',
    AlertKind.relayOpenAway => 'Ouvert pendant l\'absence',
  };

  @override
  String line(SensorAlert pAlert, Units pUnits) => switch (pAlert.kind) {
    AlertKind.frost => 'Gel : ${pAlert.display} (${pUnits.temp(pAlert.value ?? 0)})',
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
    AlertKind.relayPhoneSilent => 'Téléphone relais muet depuis ${(pAlert.value ?? 0).round()} h',
    AlertKind.relayOpenAway => 'Ouvert pendant l\'absence : ${pAlert.display}',
  };

  @override
  String get serviceTitle => 'Alerte';
  @override
  String get acOffButton => 'Éteindre les clims';
  @override
  String get awayButton => 'Absent';
  @override
  String get backButton => 'Retour';
  @override
  String get airingButton => 'Me rappeler d\'aérer';
  @override
  String get dayUnit => 'j';

  @override
  String cause(ReadCause pCause) => readCauseText(pCause);
  @override
  String get bluetoothOffTitle => 'Bluetooth coupé : les capteurs ne sont plus relevés';
  @override
  String bluetoothOffBody(String pFor) =>
      'Aucun relevé depuis $pFor. Rallume le Bluetooth du téléphone, le relevé reprendra tout seul.';
  @override
  String outageTitle(String pFor) => 'Relevé interrompu depuis $pFor';
  @override
  String outageBody(String pCause) =>
      'Aucun capteur ne répond. Cause probable : $pCause. '
      'Le relevé reprendra tout seul dès que possible.';

  @override
  String silentTitle(int pCount) =>
      pCount == 1 ? 'Un capteur ne répond plus' : '$pCount capteurs ne répondent plus';
  @override
  String silentBody(String pList) =>
      '$pList. Les autres capteurs répondent : vérifie la pile du capteur muet, '
      'ou rapproche-le du téléphone.';
  @override
  String lastRead(String pHour, String pMinute) => ', dernière lecture à $pHour h $pMinute';
}

class EnglishAlertTexts extends AlertTexts {
  const EnglishAlertTexts();

  @override
  String title(AlertKind pKind) => switch (pKind) {
    AlertKind.frost => 'Frost risk',
    AlertKind.humidity => 'High humidity',
    AlertKind.silent => 'Silent sensor',
    AlertKind.stuck => 'Frozen sensor',
    AlertKind.ventilate => 'Airing advised',
    AlertKind.maintenance => 'Maintenance due',
    AlertKind.airing => 'Airing done',
    AlertKind.window => 'Window open?',
    AlertKind.stoveNoEffect => 'Stove has no effect',
    AlertKind.acNoEffect => 'AC has no effect',
    AlertKind.acUnreachable => 'AC unreachable',
    AlertKind.windowLeftOpen => 'Window left open?',
    AlertKind.stockLow => 'Pellets running low',
    AlertKind.drift => 'Drifting sensor',
    AlertKind.mold => 'Mould risk',
    AlertKind.relayPhoneSilent => 'Relay phone silent',
    AlertKind.relayOpenAway => 'Opened while away',
  };

  @override
  String line(SensorAlert pAlert, Units pUnits) => switch (pAlert.kind) {
    AlertKind.frost => 'Frost: ${pAlert.display} (${pUnits.temp(pAlert.value ?? 0)})',
    AlertKind.humidity => 'Humidity: ${pAlert.display} (${(pAlert.value ?? 0).round()}%)',
    AlertKind.silent when pAlert.count > 1 => '${pAlert.count} silent sensors',
    AlertKind.stuck when pAlert.count > 1 => '${pAlert.count} frozen sensors',
    AlertKind.acUnreachable when pAlert.count > 1 => '${pAlert.count} AC units unreachable',
    AlertKind.silent => 'Silent sensor: ${pAlert.display}',
    AlertKind.stuck => 'Frozen sensor: ${pAlert.display}',
    AlertKind.ventilate => 'Air out: ${pAlert.display}',
    AlertKind.maintenance => 'Maintenance: ${pAlert.display}',
    AlertKind.airing => 'Airing done',
    AlertKind.window => 'Window open?: ${pAlert.display}',
    AlertKind.stoveNoEffect => 'Stove has no effect: ${pAlert.display}',
    AlertKind.acNoEffect => 'AC has no effect: ${pAlert.display}',
    AlertKind.acUnreachable => 'AC unreachable: ${pAlert.display}',
    AlertKind.windowLeftOpen => 'Window left open?: ${pAlert.display}',
    AlertKind.stockLow => 'Pellets running low',
    AlertKind.drift => 'Drift: ${pAlert.display}',
    AlertKind.mold => 'Mould risk: ${pAlert.display}',
    AlertKind.relayPhoneSilent => 'Relay phone silent for ${(pAlert.value ?? 0).round()} h',
    AlertKind.relayOpenAway => 'Opened while away: ${pAlert.display}',
  };

  @override
  String get serviceTitle => 'Alert';
  @override
  String get acOffButton => 'Turn the AC off';
  @override
  String get awayButton => 'Away';
  @override
  String get backButton => 'Back';
  @override
  String get airingButton => 'Remind me to air';
  @override
  String get dayUnit => 'd';

  @override
  String cause(ReadCause pCause) => switch (pCause) {
    ReadCause.bluetoothOff => 'Bluetooth off',
    ReadCause.noPermission => 'Bluetooth access denied to Home',
    ReadCause.locationOff => 'location off (Android needs it for Bluetooth)',
    ReadCause.batterySaver => 'battery saver on for Home, Android may stop the readings',
    ReadCause.silent => 'Bluetooth ready, but the sensors do not answer (out of range or off)',
  };
  @override
  String get bluetoothOffTitle => 'Bluetooth off: sensors are no longer read';
  @override
  String bluetoothOffBody(String pFor) =>
      'No reading for $pFor. Turn the phone Bluetooth back on, readings will resume by themselves.';
  @override
  String outageTitle(String pFor) => 'Readings stopped for $pFor';
  @override
  String outageBody(String pCause) =>
      'No sensor answers. Likely cause: $pCause. Readings will resume as soon as possible.';

  @override
  String silentTitle(int pCount) =>
      pCount == 1 ? 'A sensor stopped answering' : '$pCount sensors stopped answering';
  @override
  String silentBody(String pList) =>
      '$pList. The other sensors answer: check the silent sensor battery, '
      'or move it closer to the phone.';
  @override
  String lastRead(String pHour, String pMinute) => ', last read at $pHour:$pMinute';
}
