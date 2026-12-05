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
}
