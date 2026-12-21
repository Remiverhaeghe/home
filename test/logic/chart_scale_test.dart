import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/chart_scale.dart';

void main() {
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
    expect(tempScale(const [20, 20.5], const [17, 22]).separate, isFalse);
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
