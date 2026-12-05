import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/home_status.dart';
import 'package:home/logic/home_tone.dart';

HomeStatus _status({int alerts = 0, double? mean}) =>
    HomeStatus(alerts: alerts, climsOn: 0, stoveOn: null, trend: null, mean: mean);

void main() {
  test('une alerte en cours l\'emporte sur la température', () {
    expect(homeTone(_status(alerts: 1, mean: 21)), HomeTone.alert);
    expect(homeTone(_status(alerts: 3)), HomeTone.alert);
  });

  test('la moyenne des pièces décide : fraîche, confortable ou chaude', () {
    expect(homeTone(_status(mean: 17)), HomeTone.cold);
    expect(homeTone(_status(mean: 21)), HomeTone.comfort);
    expect(homeTone(_status(mean: 24)), HomeTone.warm);
  });

  test('les seuils sont inclus côté chaud, exclus côté frais', () {
    expect(homeTone(_status(mean: homeColdBelow)), HomeTone.comfort);
    expect(homeTone(_status(mean: homeColdBelow - 0.1)), HomeTone.cold);
    expect(homeTone(_status(mean: homeWarmFrom)), HomeTone.warm);
  });

  test('sans relevé, la teinte est inconnue', () {
    expect(homeTone(_status()), HomeTone.unknown);
  });
}
