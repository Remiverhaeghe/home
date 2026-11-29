import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/reading_check.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);
  Reading at(DateTime pAt, {double pTemp = 20, double pHumidity = 50}) =>
      Reading(at: pAt, temp: pTemp, humidity: pHumidity);

  test('des relevés en ordre ne donnent rien', () {
    final vReadings = [
      at(vNow.subtract(const Duration(minutes: 10))),
      at(vNow.subtract(const Duration(minutes: 5))),
    ];

    expect(checkReadings(vReadings, vNow).total, 0);
    expect(repairedReadings(vReadings, vNow), vReadings);
  });

  test('température ou humidité impossibles sont comptées', () {
    final vReadings = [
      at(vNow.subtract(const Duration(minutes: 1)), pTemp: 120),
      at(vNow.subtract(const Duration(minutes: 2)), pTemp: -41),
      at(vNow.subtract(const Duration(minutes: 3)), pHumidity: 101),
      at(vNow.subtract(const Duration(minutes: 4)), pHumidity: -1),
      at(vNow.subtract(const Duration(minutes: 5)), pTemp: double.nan),
      at(vNow.subtract(const Duration(minutes: 6)), pTemp: 80, pHumidity: 100),
      at(vNow.subtract(const Duration(minutes: 7)), pTemp: -40, pHumidity: 0),
    ];

    final vIssues = checkReadings(vReadings, vNow);

    expect(vIssues.outOfRange, 5);
    expect(vIssues.total, 5);
    expect(repairedReadings(vReadings, vNow), vReadings.sublist(5));
  });

  test('le futur dépasse la marge d\'une heure, pas moins', () {
    final vReadings = [
      at(vNow.add(const Duration(minutes: 59))),
      at(vNow.add(const Duration(hours: 1))),
      at(vNow.add(const Duration(hours: 1, minutes: 1))),
    ];

    expect(checkReadings(vReadings, vNow).future, 1);
    expect(repairedReadings(vReadings, vNow), vReadings.sublist(0, 2));
  });

  test('un doublon garde le premier relevé ; un relevé n\'est compté qu\'une fois', () {
    final vSame = vNow.subtract(const Duration(minutes: 5));
    final vReadings = [
      at(vSame, pTemp: 19),
      at(vSame, pTemp: 21),
      at(vNow.add(const Duration(hours: 3)), pTemp: 200),
    ];

    final vIssues = checkReadings(vReadings, vNow);

    expect(vIssues.duplicates, 1);
    expect(vIssues.future, 1);
    expect(vIssues.outOfRange, 0);
    expect(repairedReadings(vReadings, vNow).single.temp, 19);
  });

  test('les totaux de plusieurs capteurs s\'additionnent', () {
    const vA = ReadingIssues(duplicates: 1, outOfRange: 2, future: 3);
    const vB = ReadingIssues(duplicates: 4, outOfRange: 5, future: 6);

    final vSum = vA + vB;

    expect((vSum.duplicates, vSum.outOfRange, vSum.future, vSum.total), (5, 7, 9, 21));
  });
}
