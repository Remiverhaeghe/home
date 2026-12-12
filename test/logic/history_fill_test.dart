import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/history_fill.dart';
import 'package:home/logic/reading.dart';

void main() {
  Reading at(int pHour, [int pMinute = 0]) =>
      Reading(at: DateTime(2026, 12, 12, pHour, pMinute), temp: 19, humidity: 50);

  test('sans historique, rien n\'est comblé', () {
    final vFill = historyFill([at(8), at(9)], const []);

    expect((vFill.gaps, vFill.filled, vFill.added), (0, 0, 0));
  });

  test('un relevé d\'historique dans un trou le comble en partie', () {
    final vOwn = [at(8), at(8, 10), at(12), at(12, 10)];
    final vHistory = [at(9), at(10), at(11)];

    final vFill = historyFill(vOwn, vHistory);

    expect((vFill.gaps, vFill.filled, vFill.added), (1, 1, 3));
  });

  test('un trou hors de la période de l\'historique n\'est pas compté', () {
    final vOwn = [at(1), at(5), at(12), at(12, 10)];
    final vHistory = [at(14), at(15)];

    expect(historyFill(vOwn, vHistory).gaps, 0);
  });

  test('un trou que l\'historique ne couvre pas reste ouvert', () {
    final vOwn = [at(8), at(12), at(12, 10)];
    final vHistory = [at(7), at(14)];

    final vFill = historyFill(vOwn, vHistory);

    expect((vFill.gaps, vFill.filled, vFill.added), (1, 0, 0));
  });
}
