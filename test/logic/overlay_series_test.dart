import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/overlay_series.dart';
import 'package:home/logic/reading.dart';

Reading _at(int pDay, double pTemp, [double pHumidity = 50]) =>
    Reading(at: DateTime(2026, 12, pDay, 12), temp: pTemp, humidity: pHumidity);

void main() {
  test('les jours sont ceux où au moins un capteur a relevé, un trou reste un trou', () {
    final vData = overlayDays({
      'Salon': [_at(1, 20), _at(2, 21), _at(3, 22)],
      'Cave': [_at(2, 12), _at(4, 13)],
    });

    expect(vData.days, [
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 2),
      DateTime(2026, 12, 3),
      DateTime(2026, 12, 4),
    ]);
    expect(vData.series[0].temps, [20, 21, 22, null]);
    expect(vData.series[1].temps, [null, 12, null, 13]);
    expect(vData.drawable, isTrue);
  });

  test('trente jours au plus, les plus récents ; six capteurs au plus', () {
    final vLong = [
      for (var vDay = 0; vDay < 40; vDay++)
        Reading(at: DateTime(2026, 11, 1, 12).add(Duration(days: vDay)), temp: 20, humidity: 50),
    ];
    final vMany = {
      for (var vAt = 0; vAt < 8; vAt++) 'C$vAt': [_at(1, 20), _at(2, 21)],
    };

    expect(overlayDays({'A': vLong}).days, hasLength(overlayMaxDays));
    expect(overlayDays(vMany).series, hasLength(overlayMaxSensors));
  });

  test('un seul jour ne se trace pas, sans relevé non plus', () {
    expect(
      overlayDays({
        'A': [_at(1, 20)],
      }).drawable,
      isFalse,
    );
    expect(overlayDays(const {}).drawable, isFalse);
  });

  test('l\'étendue ignore les trous et dit rien quand tout est vide', () {
    final vRange = overlayRange([
      [20, null, 22],
      [null, 12.5],
    ]);

    expect(vRange!.low, 12.5);
    expect(vRange.high, 22);
    expect(
      overlayRange([
        [null],
      ]),
      isNull,
    );
  });
}
