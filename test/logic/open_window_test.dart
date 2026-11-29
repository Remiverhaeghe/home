import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/open_window.dart';
import 'package:home/logic/reading.dart';

final _base = DateTime(2026, 11, 29, 9);

Reading _r(int pMinutes, double pTemp) => Reading(
  at: _base.add(Duration(minutes: pMinutes)),
  temp: pTemp,
  humidity: 50,
);

void main() {
  final vNow = _base.add(const Duration(hours: 3));

  test('une chute rapide qui dure plus de 30 minutes est un soupçon en cours', () {
    final vFound = openWindows([_r(0, 20), _r(5, 20), _r(10, 18), _r(20, 17.5), _r(50, 17)], vNow);

    expect(vFound, hasLength(1));
    expect(vFound.single.since, _base);
    expect(vFound.single.drop, closeTo(2.5, 0.01));
    expect(vFound.single.minutes, 50);
    expect(vFound.single.ongoing, isTrue);
  });

  test('une température qui remonte termine l\'épisode', () {
    final vFound = openWindows([
      _r(0, 20),
      _r(10, 18),
      _r(30, 17.5),
      _r(50, 17.8),
      _r(60, 19.8),
    ], vNow);

    expect(vFound.single.ongoing, isFalse);
    expect(vFound.single.minutes, 50);
  });

  test('une chute brève (moins de 30 minutes) ne compte pas', () {
    expect(openWindows([_r(0, 20), _r(10, 18), _r(20, 19.9)], vNow), isEmpty);
  });

  test('une baisse lente n\'est pas une fenêtre', () {
    expect(openWindows([_r(0, 20), _r(30, 19), _r(60, 18), _r(90, 17)], vNow), isEmpty);
  });

  test('une chute de moins de 1,5 °C est ignorée', () {
    expect(openWindows([_r(0, 20), _r(10, 19), _r(40, 19), _r(60, 19)], vNow), isEmpty);
  });

  test('les relevés plus vieux que la fenêtre de recherche sont ignorés', () {
    final vOld = [_r(0, 20), _r(10, 18), _r(60, 17)];

    expect(openWindows(vOld, _base.add(const Duration(days: 3))), isEmpty);
  });

  test('deux épisodes séparés sont comptés deux fois', () {
    final vFound = openWindows([
      _r(0, 20),
      _r(10, 18),
      _r(50, 18),
      _r(60, 20),
      _r(120, 20),
      _r(130, 18),
      _r(170, 18),
    ], vNow);

    expect(vFound, hasLength(2));
  });
}
