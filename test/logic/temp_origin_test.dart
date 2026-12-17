import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/temp_origin.dart';

void main() {
  test('le modèle se lit dans le nom Bluetooth du capteur', () {
    expect(sensorModel('TP357S (5D8A)'), 'TP357S');
    expect(sensorModel('TP357S-B5D0'), 'TP357S');
    expect(sensorModel('tp357 (2B4C)'), 'TP357');
    expect(sensorModel('TP359'), 'TP359');
    expect(sensorModel('Salon'), isNull);
    expect(sensorModel('ATC_1A2B3C'), isNull);
  });

  test('l\'âge d\'une mesure s\'arrondit en minutes, heures puis jours', () {
    final vNow = DateTime(2026, 12, 16, 12);

    expect(measureAge(vNow.subtract(const Duration(minutes: 4)), vNow), (
      value: 4,
      unit: AgeUnit.minutes,
    ));
    expect(measureAge(vNow.add(const Duration(minutes: 2)), vNow), (
      value: 0,
      unit: AgeUnit.minutes,
    ));
    expect(measureAge(vNow.subtract(const Duration(minutes: 150)), vNow), (
      value: 2,
      unit: AgeUnit.hours,
    ));
    expect(measureAge(vNow.subtract(const Duration(days: 3)), vNow), (
      value: 3,
      unit: AgeUnit.days,
    ));
  });
}
