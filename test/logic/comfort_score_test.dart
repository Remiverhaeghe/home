import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/comfort.dart';
import 'package:home/logic/comfort_score.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/reading.dart';

void main() {
  const vRoom = Room(acHost: 'h', schedule: defaultSchedule);
  final vNow = DateTime(2026, 11, 29, 20);

  Reading at(DateTime pAt, double pTemp) => Reading(at: pAt, temp: pTemp, humidity: 50);

  // Lundi 23 novembre, de 8 h à 14 h toutes les 30 minutes : 13 relevés en plage de confort.
  List<Reading> daytime(double Function(int) pTemp) => [
    for (var vIndex = 0; vIndex < 13; vIndex++)
      at(DateTime(2026, 11, 23, 8).add(Duration(minutes: 30 * vIndex)), pTemp(vIndex)),
  ];

  test('la part des relevés dans la plage voulue pendant le confort', () {
    final vScore = comfortScore(
      pRoom: vRoom,
      pReadings: daytime((pIndex) => pIndex < 10 ? 21 : 18),
      pNow: vNow,
    )!;

    expect(vScore.counted, 13);
    expect(vScore.inside, 10);
    expect(vScore.percent, 77);
  });

  test('un degré d\'écart est toléré, pas plus', () {
    final vScore = comfortScore(
      pRoom: vRoom,
      pReadings: daytime((pIndex) => pIndex.isEven ? 20 : 19.9),
      pNow: vNow,
    )!;

    expect(vScore.inside, 7);
  });

  test('la nuit et les relevés trop anciens ne comptent pas', () {
    final vReadings = [
      ...daytime((_) => 21),
      at(DateTime(2026, 11, 23, 23), 10),
      at(DateTime(2026, 11, 24, 3), 10),
      at(DateTime(2026, 11, 10, 9), 10),
      at(DateTime(2026, 11, 30, 9), 10),
    ];

    final vScore = comfortScore(pRoom: vRoom, pReadings: vReadings, pNow: vNow)!;

    expect(vScore.counted, 13);
    expect(vScore.percent, 100);
  });

  test('trop peu de relevés en plage de confort : pas de score', () {
    final vFew = daytime((_) => 21).take(comfortScoreMinReadings - 1).toList();

    expect(comfortScore(pRoom: vRoom, pReadings: vFew, pNow: vNow), isNull);
    expect(comfortScore(pRoom: vRoom, pReadings: const [], pNow: vNow), isNull);
  });

  test('la température de confort de la pièce fait la référence', () {
    const vCool = Room(
      acHost: 'h',
      schedule: defaultSchedule,
      targets: RoomTargets(comfort: 19),
    );

    final vScore = comfortScore(pRoom: vCool, pReadings: daytime((_) => 19.5), pNow: vNow)!;

    expect(vScore.percent, 100);
  });
}
