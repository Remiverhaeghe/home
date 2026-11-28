import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/air_health.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vNow = DateTime(2026, 12, 15, 12);
  final vHouse = const House()
      .withPlace('A', const SensorPlace(room: 'Salle de bain'))
      .withPlace('B', const SensorPlace(room: 'Dehors', outdoor: true));

  /// Un relevé par heure, de [pFrom] à [pTo], avec [pHumidity] et [pTemp].
  List<Reading> hourly(DateTime pFrom, DateTime pTo, double pHumidity, [double pTemp = 21]) => [
    for (var vAt = pFrom; vAt.isBefore(pTo); vAt = vAt.add(const Duration(hours: 1)))
      Reading(at: vAt, temp: pTemp, humidity: pHumidity),
  ];

  test('les heures à 70 % ou plus sont cumulées et signalées à partir de 24 h', () {
    final vSensor = Sensor(
      name: 'A',
      readings: [
        ...hourly(
          vNow.subtract(const Duration(days: 6)),
          vNow.subtract(const Duration(days: 2)),
          50,
        ),
        ...hourly(vNow.subtract(const Duration(hours: 30)), vNow, 75),
      ],
    );

    final vRooms = moldRooms([vSensor], vHouse, vNow);

    expect(vRooms.single.name, 'Salle de bain');
    expect(vRooms.single.hours, closeTo(30, 1));
    expect(vRooms.single.risk, isTrue);
  });

  test('une pièce sèche, ou un capteur dehors, ne sort pas', () {
    final vDry = Sensor(
      name: 'A',
      readings: hourly(vNow.subtract(const Duration(days: 3)), vNow, 45),
    );
    final vOutside = Sensor(
      name: 'B',
      readings: hourly(vNow.subtract(const Duration(days: 3)), vNow, 95),
    );

    expect(moldRooms([vDry, vOutside], vHouse, vNow), isEmpty);
  });

  test('quelques heures humides ne sont pas un risque', () {
    final vSensor = Sensor(
      name: 'A',
      readings: hourly(vNow.subtract(const Duration(hours: 5)), vNow, 80),
    );

    final vRooms = moldRooms([vSensor], vHouse, vNow);

    expect(vRooms.single.risk, isFalse);
  });

  test('le confort est comparé à la semaine d\'avant', () {
    final vSensor = Sensor(
      name: 'A',
      readings: [
        // Semaine d'avant : un jour sur deux trop froid ; cette semaine : toujours en confort
        ...hourly(
          vNow.subtract(const Duration(days: 14)),
          vNow.subtract(const Duration(days: 11)),
          50,
          15,
        ),
        ...hourly(
          vNow.subtract(const Duration(days: 11)),
          vNow.subtract(const Duration(days: 7)),
          50,
        ),
        ...hourly(vNow.subtract(const Duration(days: 7)), vNow, 50),
      ],
    );

    final vTrends = comfortTrends([vSensor], vHouse, vNow);

    expect(vTrends.single.name, 'Salle de bain');
    expect(vTrends.single.thisWeek, closeTo(1, 0.02));
    expect(vTrends.single.lastWeek, closeTo(4 / 7, 0.05));
    expect(vTrends.single.points, greaterThan(30));
  });

  test('sans assez de relevés sur une des deux semaines, pas de tendance', () {
    final vSensor = Sensor(
      name: 'A',
      readings: hourly(vNow.subtract(const Duration(days: 7)), vNow, 50),
    );

    expect(comfortTrends([vSensor], vHouse, vNow), isEmpty);
  });
}
