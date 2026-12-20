import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/chart_scale.dart';

void main() {
  zoomTests();

  test('sans extérieur, l\'échelle suit l\'intérieur', () {
    final vScale = tempScale(const [19, 22], const []);

    expect(vScale.separate, isFalse);
    expect(vScale.low, 19);
    expect(vScale.high, 22);
  });

  test('un extérieur proche garde une échelle commune', () {
    final vScale = tempScale(const [18, 24], const [10, 20]);

    expect(vScale.separate, isFalse);
    expect(vScale.low, 10);
    expect(vScale.high, 24);
    expect(vScale.outdoorLow, 10);
  });

  test('-15 dehors et 24 dedans : l\'intérieur garde son échelle, l\'extérieur la sienne', () {
    final vScale = tempScale(const [22, 24], const [-15, -2]);

    expect(vScale.separate, isTrue);
    expect(vScale.low, 22);
    expect(vScale.high, 24);
    expect(vScale.outdoorLow, -15);
    expect(vScale.outdoorHigh, -2);
  });

  test('un intérieur très stable ne force pas à lui seul une échelle séparée', () {
    expect(tempScale(const [20, 20.5], const [14, 22]).separate, isFalse);
    expect(tempScale(const [20, 20.5], const [-10, 22]).separate, isTrue);
  });

  test('sans intérieur, tout se lit sur l\'extérieur', () {
    final vScale = tempScale(const [], const [3, 8]);

    expect(vScale.separate, isFalse);
    expect(vScale.low, 3);
    expect(vScale.high, 8);
    expect(tempScale(const [], const []).low, 0);
  });
}

void zoomTests() {
  final vFrom = DateTime(2026, 12, 1);
  final vTo = DateTime(2026, 12, 8);

  test('un pincement qui écarte les doigts rapproche la fenêtre autour du point visé', () {
    final vWindow = zoomWindow(
      pFullFrom: vFrom,
      pFullTo: vTo,
      pBaseFrom: vFrom,
      pBaseTo: vTo,
      pScale: 2,
      pStartFocus: 0.5,
      pFocus: 0.5,
    );

    expect(vWindow.to.difference(vWindow.from), const Duration(hours: 84));
    expect(vWindow.from, DateTime(2026, 12, 2, 12));
  });

  test('la fenêtre reste dans les relevés et ne descend pas sous la durée minimale', () {
    final vLeft = zoomWindow(
      pFullFrom: vFrom,
      pFullTo: vTo,
      pBaseFrom: vFrom,
      pBaseTo: vTo,
      pScale: 4,
      pStartFocus: 0,
      pFocus: 0.9,
    );

    expect(vLeft.from, vFrom);

    final vTiny = zoomWindow(
      pFullFrom: vFrom,
      pFullTo: vTo,
      pBaseFrom: vFrom,
      pBaseTo: vTo,
      pScale: 100000,
      pStartFocus: 0.5,
      pFocus: 0.5,
    );

    expect(vTiny.to.difference(vTiny.from), const Duration(minutes: 30));

    final vOut = zoomWindow(
      pFullFrom: vFrom,
      pFullTo: vTo,
      pBaseFrom: DateTime(2026, 12, 3),
      pBaseTo: DateTime(2026, 12, 5),
      pScale: 0.01,
      pStartFocus: 0.5,
      pFocus: 0.5,
    );

    expect((from: vOut.from, to: vOut.to), (from: vFrom, to: vTo));
  });
}
