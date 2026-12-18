import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/read_effort.dart';

void main() {
  test('capteur qui répond : deux essais de 30 s et la reprise rapide', () {
    for (final vMisses in [0, 1, 2]) {
      final vEffort = readEffort(vMisses);
      expect(vEffort.tries, 2);
      expect(vEffort.wait, const Duration(seconds: 30));
      expect(vEffort.quickRetry, isTrue);
    }
  });

  test('capteur muet depuis plusieurs tours : un seul essai court, sans reprise', () {
    for (final vMisses in [3, 12, 132]) {
      final vEffort = readEffort(vMisses);
      expect(vEffort.tries, 1);
      expect(vEffort.wait, const Duration(seconds: 35));
      expect(vEffort.quickRetry, isFalse);
    }
  });

  test('dès qu\'un tour réussit, la patience complète revient', () {
    expect(readEffort(0).tries, 2);
  });

  test('loin de la maison, un seul capteur est essayé, à tour de rôle', () {
    expect(ranksToTry(4, pAllMissedBefore: true, pHeard: 0, pRound: 0), [0]);
    expect(ranksToTry(4, pAllMissedBefore: true, pHeard: 0, pRound: 5), [1]);
  });

  test('un capteur entendu, un tour réussi ou pas d'écoute : tous sont essayés', () {
    expect(ranksToTry(3, pAllMissedBefore: true, pHeard: 1, pRound: 2), [0, 1, 2]);
    expect(ranksToTry(3, pAllMissedBefore: false, pHeard: 0, pRound: 2), [0, 1, 2]);
    expect(ranksToTry(3, pAllMissedBefore: true, pHeard: null, pRound: 2), [0, 1, 2]);
  });

  test('sans capteur suivi, rien à essayer', () {
    expect(ranksToTry(0, pAllMissedBefore: true, pHeard: 0, pRound: 1), isEmpty);
  });
}
