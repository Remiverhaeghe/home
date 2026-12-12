import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/lone_spike.dart';
import 'package:home/logic/reading.dart';

Reading _at(int pMinutes, double pTemp, [double pHumidity = 50]) => Reading(
  at: DateTime(2026, 12, 12, 10).add(Duration(minutes: pMinutes)),
  temp: pTemp,
  humidity: pHumidity,
);

void main() {
  test('un relevé qui saute seul après deux relevés accordés est un saut isolé', () {
    expect(isLoneSpike([_at(0, 20), _at(5, 20.2), _at(10, 3)]), isTrue);
    expect(isLoneSpike([_at(0, 50, 45), _at(5, 50, 46), _at(10, 50, 95)]), isFalse);
    expect(isLoneSpike([_at(0, 20, 45), _at(5, 20, 46), _at(10, 20, 90)]), isTrue);
  });

  test('une chute qui se confirme, ou trop peu de relevés, n\'est pas un saut isolé', () {
    expect(isLoneSpike([_at(0, 20), _at(5, 3), _at(10, 3)]), isFalse);
    expect(isLoneSpike([_at(0, 20), _at(5, 3)]), isFalse);
    expect(isLoneSpike([_at(0, 20), _at(5, 20), _at(60, 3)]), isFalse);
    expect(isLoneSpike([_at(0, 20), _at(5, 20.2), _at(10, 21)]), isFalse);
  });

  test('un saut isolé ne déclenche pas d\'alerte de gel', () {
    final vNow = DateTime(2026, 12, 12, 10, 11);
    final vSensor = Sensor(name: 'a', readings: [_at(0, 20), _at(5, 20.2), _at(10, -3)]);

    final vAlerts = evaluateAlerts([vSensor], vNow);

    expect(vAlerts.where((pAlert) => pAlert.kind == AlertKind.frost), isEmpty);
  });
}
