import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/moved_sensors.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 11, 29, 10);

/// Huit relevés par jour (toutes les 3 h) pour chaque jour demandé, avant aujourd'hui.
Sensor _sensor(
  String pName,
  double Function(int pDaysAgo) pTemp,
  double Function(int) pHumidity, {
  int days = 16,
}) {
  final vToday = DateTime(2026, 11, 29);

  return Sensor(
    name: pName,
    readings: [
      for (var vAgo = days; vAgo >= 1; vAgo--)
        for (var vHour = 0; vHour < 24; vHour += 3)
          Reading(
            at: vToday.subtract(Duration(days: vAgo)).add(Duration(hours: vHour)),
            temp: pTemp(vAgo),
            humidity: pHumidity(vAgo),
          ),
    ],
  );
}

void main() {
  test('deux jours à 15 °C et 70 % après deux semaines à 20 °C et 50 % : déplacé', () {
    final vSensor = _sensor('a', (pAgo) => pAgo <= 2 ? 15 : 20, (pAgo) => pAgo <= 2 ? 70 : 50);

    final vMoved = movedSensors([vSensor], _now);

    expect(vMoved.single.sensor.name, 'a');
    expect(vMoved.single.tempGap, closeTo(-5, 1e-9));
    expect(vMoved.single.humidityGap, closeTo(20, 1e-9));
  });

  test('un seul jour différent : pas déplacé', () {
    final vSensor = _sensor('a', (pAgo) => pAgo == 1 ? 15 : 20, (pAgo) => pAgo == 1 ? 70 : 50);

    expect(movedSensors([vSensor], _now), isEmpty);
  });

  test('un changement de température seul, sans humidité : pas déplacé', () {
    final vSensor = _sensor('a', (pAgo) => pAgo <= 2 ? 15 : 20, (_) => 50);

    expect(movedSensors([vSensor], _now), isEmpty);
  });

  test('une pièce plus chaude et plus sèche compte aussi', () {
    final vSensor = _sensor('a', (pAgo) => pAgo <= 2 ? 25 : 20, (pAgo) => pAgo <= 2 ? 30 : 50);

    expect(movedSensors([vSensor], _now), hasLength(1));
  });

  test('moins de sept jours de référence : pas de verdict', () {
    final vSensor = _sensor(
      'a',
      (pAgo) => pAgo <= 2 ? 15 : 20,
      (pAgo) => pAgo <= 2 ? 70 : 50,
      days: 6,
    );

    expect(movedSensors([vSensor], _now), isEmpty);
  });

  test('le plus gros écart vient en premier', () {
    final vSmall = _sensor('petit', (pAgo) => pAgo <= 2 ? 16 : 20, (pAgo) => pAgo <= 2 ? 65 : 50);
    final vBig = _sensor('grand', (pAgo) => pAgo <= 2 ? 10 : 20, (pAgo) => pAgo <= 2 ? 80 : 50);

    expect(movedSensors([vSmall, vBig], _now).map((pMoved) => pMoved.sensor.name), [
      'grand',
      'petit',
    ]);
  });
}
