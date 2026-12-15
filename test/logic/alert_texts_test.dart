import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alert_texts.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/read_outage.dart';
import 'package:home/logic/units.dart';

void main() {
  const vFrench = FrenchAlertTexts();
  const vEnglish = EnglishAlertTexts();

  test('la langue choisit ses textes, le français reste celui de départ', () {
    expect(AlertTexts.of('en'), isA<EnglishAlertTexts>());
    expect(AlertTexts.of('fr'), isA<FrenchAlertTexts>());
    expect(AlertTexts.of('de'), isA<FrenchAlertTexts>());
  });

  test('chaque sorte d\'alerte a un titre et une ligne dans les deux langues', () {
    for (final vTexts in const <AlertTexts>[vFrench, vEnglish]) {
      for (final vKind in AlertKind.values) {
        final vAlert = SensorAlert(sensorName: 'Salon', kind: vKind, value: 3);
        final vGrouped = SensorAlert(sensorName: '*', kind: vKind, count: 4);
        expect(vTexts.title(vKind), isNotEmpty);
        expect(vTexts.line(vAlert, Units()), isNotEmpty);
        expect(vTexts.line(vGrouped, Units()), isNotEmpty);
      }
      for (final vCause in ReadCause.values) {
        expect(vTexts.cause(vCause), isNotEmpty);
      }
      expect(vTexts.serviceTitle, isNotEmpty);
      expect(vTexts.acOffButton, isNotEmpty);
      expect(vTexts.airingButton, isNotEmpty);
    }
  });

  test('le résumé suit la langue des unités', () {
    const vAlert = SensorAlert(sensorName: 'Salon', kind: AlertKind.humidity, value: 74);

    expect(alertSummary([vAlert]), 'Humidité : Salon (74 %)');
    expect(alertSummary([vAlert], pUnits: Units(pLocale: 'en')), 'Humidity: Salon (74%)');
    expect(
      alertSummary([
        const SensorAlert(sensorName: '*', kind: AlertKind.silent, count: 3),
      ], pUnits: Units(pLocale: 'en')),
      '3 silent sensors',
    );
  });

  test('les durées comptent les jours en « j » ou en « d »', () {
    const vFor = Duration(days: 1, hours: 3);

    expect(vFrench.duration(vFor), '1 j 3 h');
    expect(vEnglish.duration(vFor), '1 d 3 h');
    expect(vEnglish.duration(const Duration(minutes: 125)), '2 h 05');
    expect(vEnglish.duration(const Duration(minutes: 45)), '45 min');
  });

  test('les avis de relevé interrompu existent en anglais', () {
    final vOff = outageNotice(
      const Duration(minutes: 20),
      ReadCause.bluetoothOff,
      pTexts: vEnglish,
    );
    final vSaver = outageNotice(
      const Duration(hours: 3),
      ReadCause.batterySaver,
      pTexts: vEnglish,
    );

    expect(vOff.title, 'Bluetooth off: sensors are no longer read');
    expect(vOff.body, contains('20 min'));
    expect(vSaver.title, 'Readings stopped for 3 h');
    expect(vSaver.body, contains('battery saver'));
  });

  test('l\'avis de capteurs muets existe en anglais, avec l\'heure de dernière lecture', () {
    final vOne = silentSensorsNotice(
      [(name: 'Cave', silent: const Duration(hours: 2))],
      pNow: DateTime(2026, 12, 16, 10, 30),
      pTexts: vEnglish,
    );
    final vTwo = silentSensorsNotice([
      (name: 'Cave', silent: const Duration(hours: 2)),
      (name: 'Grenier', silent: const Duration(hours: 1)),
    ], pTexts: vEnglish);

    expect(vOne.title, 'A sensor stopped answering');
    expect(vOne.body, startsWith('Cave (2 h, last read at 08:30).'));
    expect(vTwo.title, '2 sensors stopped answering');
  });
}
