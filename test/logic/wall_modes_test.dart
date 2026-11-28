import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/wall_modes.dart';

void main() {
  test('le mode nuit court de 22 h à 6 h', () {
    expect(isWallNight(DateTime(2026, 12, 1, 21, 59)), isFalse);
    expect(isWallNight(DateTime(2026, 12, 1, 22)), isTrue);
    expect(isWallNight(DateTime(2026, 12, 2, 5, 59)), isTrue);
    expect(isWallNight(DateTime(2026, 12, 2, 6)), isFalse);
  });

  test('les pages se comptent par blocs de six tuiles', () {
    expect(wallPageCount(0), 1);
    expect(wallPageCount(6), 1);
    expect(wallPageCount(7), 2);
    expect(wallPageCount(13), 3);
  });

  test('sans dépassement, la page reste la première', () {
    expect(wallPageAt(4, DateTime(2026, 12, 1, 8, 30, 45)), 0);
  });

  test('la page change toutes les trente secondes et reboucle', () {
    final vStart = DateTime.fromMillisecondsSinceEpoch(0).add(const Duration(days: 1));
    final vPages = [
      for (var vStep = 0; vStep < 4; vStep++)
        wallPageAt(8, vStart.add(Duration(seconds: vStep * wallPageSeconds))),
    ];

    expect(vPages[1], isNot(vPages[0]));
    expect(vPages[2], vPages[0]);
    expect(vPages[3], vPages[1]);
  });

  test('une page contient au plus six tuiles', () {
    final vItems = List.generate(8, (pIndex) => pIndex);

    expect(wallPage(vItems, 0), [0, 1, 2, 3, 4, 5]);
    expect(wallPage(vItems, 1), [6, 7]);
  });
}
