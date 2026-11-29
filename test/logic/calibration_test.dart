import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/calibration.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vStart = DateTime(2026, 11, 20, 8);

  List<Reading> series(
    double Function(int) pTemp, {
    int pCount = 40,
    Duration pShift = Duration.zero,
  }) => [
    for (var vIndex = 0; vIndex < pCount; vIndex++)
      Reading(
        at: vStart.add(Duration(minutes: 10 * vIndex)).add(pShift),
        temp: pTemp(vIndex),
        humidity: 50,
      ),
  ];

  test('deux capteurs côte à côte avec un écart stable : le décalage est conseillé', () {
    final vA = series((pIndex) => 20 + (pIndex % 5) * 0.1);
    final vB = series((pIndex) => 19.4 + (pIndex % 5) * 0.1, pShift: const Duration(minutes: 2));

    final vAdvice = calibrationAdvice(vA, vB)!;

    expect(vAdvice.pairs, 40);
    expect(vAdvice.medianGap, closeTo(0.6, 1e-9));
    expect(vAdvice.reliable, isTrue);
    expect(vAdvice.needed, isTrue);
    expect(vAdvice.offsetForB, 0.6);
  });

  test('le décalage déjà donné à A est suivi par B', () {
    final vA = series((_) => 20);
    final vB = series((_) => 19.5);

    expect(calibrationAdvice(vA, vB, pReferenceOffset: 0.5)!.offsetForB, 1);
  });

  test('un écart qui varie : pas fiable, rien à recaler', () {
    final vA = series((_) => 20);
    final vB = series((pIndex) => 20 - (pIndex % 2 == 0 ? 0 : 2));

    final vAdvice = calibrationAdvice(vA, vB)!;

    expect(vAdvice.reliable, isFalse);
    expect(vAdvice.needed, isFalse);
  });

  test('des capteurs déjà d\'accord n\'ont rien à recaler', () {
    final vAdvice = calibrationAdvice(series((_) => 20), series((_) => 19.9))!;

    expect(vAdvice.reliable, isTrue);
    expect(vAdvice.needed, isFalse);
  });

  test('trop peu de paires : aucun conseil', () {
    expect(calibrationAdvice(series((_) => 20, pCount: 23), series((_) => 19)), isNull);
    expect(calibrationAdvice(const [], const []), isNull);
  });

  test('des relevés trop éloignés dans le temps ne s\'apparient pas', () {
    final vB = series((_) => 19, pShift: const Duration(hours: 10));

    expect(pairedGaps(series((_) => 20), vB), isEmpty);
  });

  test('chaque relevé de B ne sert qu\'une fois', () {
    final vA = [
      Reading(at: vStart, temp: 20, humidity: 50),
      Reading(at: vStart.add(const Duration(minutes: 1)), temp: 20, humidity: 50),
    ];
    final vB = [Reading(at: vStart, temp: 19, humidity: 50)];

    expect(pairedGaps(vA, vB), [1]);
  });
}
