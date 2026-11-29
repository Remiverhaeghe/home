import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/series_summary.dart';

void main() {
  test('une série donne ses extrêmes, leur rang et sa dernière valeur', () {
    final vSummary = summarizeSeries([18, 17, 21, 20])!;

    expect(vSummary.count, 4);
    expect(vSummary.low, 17);
    expect(vSummary.lowIndex, 1);
    expect(vSummary.high, 21);
    expect(vSummary.highIndex, 2);
    expect(vSummary.last, 20);
    expect(vSummary.isFlat, isFalse);
  });

  test('à égalité, c\'est la première valeur qui compte', () {
    final vSummary = summarizeSeries([20, 18, 18, 20])!;

    expect(vSummary.lowIndex, 1);
    expect(vSummary.highIndex, 0);
  });

  test('sous deux valeurs, il n\'y a rien à décrire', () {
    expect(summarizeSeries([]), isNull);
    expect(summarizeSeries([19]), isNull);
  });

  test('une courbe qui ne bouge pas est dite plate', () {
    expect(summarizeSeries([20, 20.05, 20.1])!.isFlat, isTrue);
    expect(summarizeSeries([20, 20.2])!.isFlat, isFalse);
  });
}
