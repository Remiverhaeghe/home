import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/room_lag.dart';

final _now = DateTime(2026, 12, 10, 12);

/// Variations pseudo-aléatoires reproductibles, de -0,5 à 0,5 °C par pas de 10 minutes.
List<double> _steps(int pSeed, int pCount) {
  var vState = pSeed;
  final rSteps = <double>[];
  for (var vIndex = 0; vIndex < pCount; vIndex++) {
    vState = (vState * 1103515245 + 12345) & 0x7fffffff;
    rSteps.add((vState % 1000) / 1000 - 0.5);
  }

  return rSteps;
}

/// Relevés toutes les 10 minutes sur les trois derniers jours, calés sur la grille de la fonction.
List<Reading> _series(List<double> pValues) {
  final vStart = _now.subtract(const Duration(days: 7));

  return [
    for (var vIndex = 0; vIndex < pValues.length; vIndex++)
      Reading(
        at: vStart.add(Duration(minutes: 10 * (4 * 144 + vIndex))),
        temp: pValues[vIndex],
        humidity: 50,
      ),
  ];
}

List<double> _walk(List<double> pSteps) {
  var vValue = 20.0;

  return [
    for (final vStep in pSteps) vValue += vStep,
  ];
}

void main() {
  final vA = _walk(_steps(7, 430));

  test('une pièce qui suit l\'autre trois cases plus tard est suivie de 30 minutes', () {
    final vB = [...List.filled(3, vA.first), ...vA.take(vA.length - 3)];

    final vLag = roomLag(_series(vA), _series(vB), _now);

    expect(vLag, isNotNull);
    expect(vLag!.minutes, 30);
    expect(vLag.correlation, greaterThan(0.9));
  });

  test('l\'ordre des pièces inverse le signe', () {
    final vB = [...List.filled(3, vA.first), ...vA.take(vA.length - 3)];

    expect(roomLag(_series(vB), _series(vA), _now)!.minutes, -30);
  });

  test('deux courbes identiques n\'ont pas de décalage', () {
    expect(roomLag(_series(vA), _series(vA), _now)!.minutes, 0);
  });

  test('deux courbes sans lien ne donnent rien', () {
    final vOther = _walk(_steps(99, 430));

    expect(roomLag(_series(vA), _series(vOther), _now), isNull);
  });

  test('trop peu de relevés ne donnent rien', () {
    expect(roomLag(_series(vA.take(40).toList()), _series(vA.take(40).toList()), _now), isNull);
  });
}
