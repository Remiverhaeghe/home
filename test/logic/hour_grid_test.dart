import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/hour_grid.dart';
import 'package:home/logic/reading.dart';

void main() {
  final vNow = DateTime(2026, 12, 12, 20);

  Reading at(int pDay, int pHour, int pMinute, double pTemp) => Reading(
    at: DateTime(2026, 12, pDay, pHour, pMinute),
    temp: pTemp,
    humidity: 50,
  );

  test('sans relevé, la grille est vide', () {
    expect(hourGrid(const [], vNow).isEmpty, isTrue);
  });

  test('chaque heure est la moyenne de ses relevés, les heures sans relevé restent vides', () {
    final vGrid = hourGrid([at(12, 8, 0, 18), at(12, 8, 30, 20), at(12, 9, 0, 22)], vNow);

    expect(vGrid.rows, hasLength(1));
    expect(vGrid.rows.single.hours[8], 19);
    expect(vGrid.rows.single.hours[9], 22);
    expect(vGrid.rows.single.hours[10], isNull);
    expect((vGrid.min, vGrid.max), (19.0, 22.0));
  });

  test('les jours sans relevé sont retirés, du plus ancien au plus récent', () {
    final vGrid = hourGrid([at(12, 8, 0, 18), at(5, 8, 0, 15)], vNow);

    expect(vGrid.rows.map((pRow) => pRow.day.day), [5, 12]);
  });

  test('les relevés de plus de 30 jours ou à venir sont ignorés', () {
    final vGrid = hourGrid([
      Reading(at: DateTime(2026, 10, 1, 8), temp: 5, humidity: 50),
      Reading(at: DateTime(2026, 12, 13, 8), temp: 30, humidity: 50),
      at(12, 8, 0, 18),
    ], vNow);

    expect(vGrid.rows, hasLength(1));
    expect((vGrid.min, vGrid.max), (18.0, 18.0));
  });
}
