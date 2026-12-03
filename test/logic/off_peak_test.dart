import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/off_peak.dart';

void main() {
  const vNight = OffPeak(startMinute: 22 * 60 + 30, endMinute: 6 * 60 + 30);
  const vLead = Duration(minutes: 45);

  test('la plage passe minuit', () {
    expect(vNight.contains(DateTime(2026, 12, 7, 23)), isTrue);
    expect(vNight.contains(DateTime(2026, 12, 7, 6, 29)), isTrue);
    expect(vNight.contains(DateTime(2026, 12, 7, 6, 30)), isFalse);
    expect(vNight.contains(DateTime(2026, 12, 7, 14)), isFalse);
  });

  test('une plage dans la journée', () {
    const vNoon = OffPeak(startMinute: 12 * 60, endMinute: 14 * 60);
    expect(vNoon.contains(DateTime(2026, 12, 7, 13)), isTrue);
    expect(vNoon.contains(DateTime(2026, 12, 7, 14)), isFalse);
  });

  test('la plage doit avoir une durée et des bornes dans la journée', () {
    expect(const OffPeak(startMinute: 60, endMinute: 60).isValid, isFalse);
    expect(const OffPeak(startMinute: 1440, endMinute: 60).isValid, isFalse);
    expect(const OffPeak(startMinute: -1, endMinute: 60).isValid, isFalse);
    expect(vNight.isValid, isTrue);
  });

  test('chauffer avant la fin de la plage quand le départ la suit de moins d\'une heure', () {
    // La plage finit à 6 h 30, le départ du chauffage serait à 7 h
    final vStart = DateTime(2026, 12, 7, 7);

    expect(vNight.preheatStart(vStart, vLead), DateTime(2026, 12, 7, 5, 45));
  });

  test('pas de changement quand la plage finit trop tôt, ou après le départ', () {
    expect(vNight.preheatStart(DateTime(2026, 12, 7, 8), vLead), DateTime(2026, 12, 7, 8));
    expect(vNight.preheatStart(DateTime(2026, 12, 7, 6), vLead), DateTime(2026, 12, 7, 6));
    expect(vNight.preheatStart(DateTime(2026, 12, 7, 6, 30), vLead), DateTime(2026, 12, 7, 6, 30));
  });

  test('la fin de plage de la veille compte avant minuit', () {
    const vLate = OffPeak(startMinute: 20 * 60, endMinute: 23 * 60 + 30);
    expect(vLate.lastEndAtOrBefore(DateTime(2026, 12, 7, 0, 10)), DateTime(2026, 12, 6, 23, 30));
  });

  test('le JSON se relit, une valeur abîmée donne null', () {
    expect(OffPeak.fromJson(vNight.toJson()), vNight);
    expect(OffPeak.fromJson({'debut': 5, 'fin': 5}), isNull);
    expect(OffPeak.fromJson({'debut': '5', 'fin': 6}), isNull);
    expect(OffPeak.fromJson('x'), isNull);
    expect(vNight.hashCode, OffPeak.fromJson(vNight.toJson()).hashCode);
  });
}
