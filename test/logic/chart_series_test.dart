import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/chart_series.dart';
import 'package:home/logic/reading.dart';

final _start = DateTime(2026, 12, 1);

/// Un relevé toutes les 10 minutes pendant [pHours] heures, 18 °C qui monte de 0,01 °C par relevé.
List<Reading> _series(int pHours, {DateTime? pAt}) => [
  for (var vStep = 0; vStep < pHours * 6; vStep++)
    Reading(
      at: (pAt ?? _start).add(Duration(minutes: 10 * vStep)),
      temp: 18 + 0.01 * vStep,
      humidity: 50 + (vStep % 2),
    ),
];

void main() {
  group('chartWindow', () {
    test('finit au dernier relevé et ne remonte pas avant le premier', () {
      final vReadings = _series(48);
      final vDay = chartWindow(vReadings, ChartSpan.day)!;
      expect(vDay.to, vReadings.last.at);
      expect(vDay.from, vReadings.last.at.subtract(const Duration(hours: 24)));
      final vMonth = chartWindow(vReadings, ChartSpan.month)!;
      expect(vMonth.from, vReadings.first.at);
      expect(chartWindow(const [], ChartSpan.week), isNull);
    });
  });

  group('bucketReadings', () {
    test('regroupe en au plus 96 paquets, du plus ancien au plus récent', () {
      final vReadings = _series(48);
      final vWindow = chartWindow(vReadings, ChartSpan.all)!;
      final vPoints = bucketReadings(vReadings, pFrom: vWindow.from, pTo: vWindow.to);
      expect(vPoints.length, lessThanOrEqualTo(chartMaxPoints));
      expect(vPoints.length, greaterThan(40));
      for (var vAt = 1; vAt < vPoints.length; vAt++) {
        expect(vPoints[vAt].at.isAfter(vPoints[vAt - 1].at), isTrue);
      }
      for (final vPoint in vPoints) {
        expect(vPoint.tempMin <= vPoint.temp && vPoint.temp <= vPoint.tempMax, isTrue);
      }
    });

    test('un trou de relevés interrompt la courbe', () {
      final vReadings = [..._series(6), ..._series(6, pAt: _start.add(const Duration(hours: 20)))];
      final vWindow = chartWindow(vReadings, ChartSpan.all)!;
      final vPoints = bucketReadings(vReadings, pFrom: vWindow.from, pTo: vWindow.to);
      expect(vPoints.where((pPoint) => pPoint.gapBefore), hasLength(1));
      expect(vPoints.first.gapBefore, isFalse);
    });

    test('rien hors de la fenêtre', () {
      final vPoints = bucketReadings(
        _series(2),
        pFrom: _start.add(const Duration(days: 3)),
        pTo: _start.add(const Duration(days: 4)),
      );
      expect(vPoints, isEmpty);
    });
  });

  group('chartStats', () {
    test('extrêmes avec leur instant, et moyennes', () {
      final vReadings = _series(2);
      final vStats = chartStats(
        vReadings,
        pFrom: vReadings.first.at,
        pTo: vReadings.last.at,
      )!;
      expect(vStats.tempMin, 18);
      expect(vStats.tempMinAt, vReadings.first.at);
      expect(vStats.tempMax, closeTo(18.11, 0.001));
      expect(vStats.tempMaxAt, vReadings.last.at);
      expect(vStats.humidityMin, 50);
      expect(vStats.humidityMax, 51);
      expect(vStats.humidityMean, closeTo(50.5, 0.01));
    });

    test('sans relevé dans la fenêtre, rien', () {
      expect(chartStats(const [], pFrom: _start, pTo: _start), isNull);
    });
  });
}
