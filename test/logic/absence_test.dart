import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/absence.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 12);
  const vOutdoor = {'Jardin'};

  Sensor sensor(String pName, List<double> pHumidities, {int pDays = 4}) => Sensor(
    name: pName,
    readings: [
      for (var vIndex = 0; vIndex < pHumidities.length; vIndex++)
        Reading(
          at: vNow.subtract(
            Duration(
              minutes:
                  ((pHumidities.length - 1 - vIndex) * pDays * 24 * 60) ~/ (pHumidities.length - 1),
            ),
          ),
          temp: 17,
          humidity: pHumidities[vIndex],
        ),
    ],
  );

  test('humidité plate partout pendant trois jours : absence probable', () {
    final vSensors = [
      sensor('Salon', [50, 51, 50, 52, 51]),
      sensor('Bain', [55, 56, 55, 55, 56]),
    ];

    expect(absenceLikely(vSensors, vOutdoor, vNow), isTrue);
  });

  test('une douche dans une pièce : quelqu\'un est là', () {
    final vSensors = [
      sensor('Salon', [50, 51, 50, 52, 51]),
      sensor('Bain', [55, 80, 55, 62, 56]),
    ];

    expect(absenceLikely(vSensors, vOutdoor, vNow), isFalse);
  });

  test('relevés trop récents pour couvrir trois jours : pas de proposition', () {
    final vSensors = [
      sensor('Salon', [50, 51, 50, 52, 51], pDays: 2),
    ];

    expect(absenceLikely(vSensors, vOutdoor, vNow), isFalse);
  });

  test('le dehors est ignoré, et sans pièce rien n\'est proposé', () {
    expect(
      absenceLikely(
        [
          sensor('Jardin', [50, 70, 50, 70, 50]),
        ],
        vOutdoor,
        vNow,
      ),
      isFalse,
    );
    expect(absenceLikely(const [], vOutdoor, vNow), isFalse);
  });

  test('un capteur muet depuis longtemps ne permet pas de conclure', () {
    final vOld = sensor('Salon', [50, 51, 50, 52, 51]);
    final vLater = vNow.add(const Duration(hours: 5));

    expect(absenceLikely([vOld], vOutdoor, vLater), isFalse);
  });
}
