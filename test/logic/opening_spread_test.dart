import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/open_window.dart';
import 'package:home/logic/opening_spread.dart';
import 'package:home/logic/reading.dart';

final _since = DateTime(2026, 12, 10, 9);

Sensor _sensor(String pName, List<double> pTemps) => Sensor(
  name: pName,
  readings: [
    for (var vIndex = 0; vIndex < pTemps.length; vIndex++)
      Reading(
        at: _since.add(Duration(minutes: 20 * vIndex)),
        temp: pTemps[vIndex],
        humidity: 50,
      ),
  ],
);

void main() {
  final vWindow = OpenWindow(since: _since, drop: 2, minutes: 60, ongoing: true);

  test('les pièces qui ont baissé d\'au moins 0,5 °C sont nommées', () {
    final vResult = openingSpread(vWindow, [
      _sensor('cuisine', [20, 19.6, 19.2, 19]),
      _sensor('salon', [21, 21, 20.9, 21]),
    ]);

    expect(vResult, ['cuisine']);
  });

  test('une pièce avec trop peu de relevés n\'est pas jugée', () {
    expect(
      openingSpread(vWindow, [
        _sensor('cave', [20, 18]),
      ]),
      isEmpty,
    );
  });

  test('une baisse après la fenêtre de 90 minutes ne compte pas', () {
    expect(
      openingSpread(vWindow, [
        _sensor('garage', [20, 20, 20, 20, 20, 18, 17]),
      ]),
      isEmpty,
    );
  });
}
