import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/appearance.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/sun_times.dart';

/// Minutes depuis minuit UTC.
int _utcMinutes(DateTime pAt) => pAt.toUtc().hour * 60 + pAt.toUtc().minute;

void main() {
  const paris = HouseLocation(label: 'Paris', latitude: 48.8566, longitude: 2.3522);

  group('lever et coucher du soleil', () {
    test('Paris au solstice d\'hiver : lever vers 7 h 42 UTC, coucher vers 15 h 56 UTC', () {
      final vSun = sunTimes(48.8566, 2.3522, DateTime(2026, 12, 21))!;

      expect((_utcMinutes(vSun.sunrise) - (7 * 60 + 42)).abs(), lessThanOrEqualTo(4));
      expect((_utcMinutes(vSun.sunset) - (15 * 60 + 56)).abs(), lessThanOrEqualTo(4));
    });

    test('Paris au solstice d\'été : lever vers 3 h 47 UTC, coucher vers 19 h 57 UTC', () {
      final vSun = sunTimes(48.8566, 2.3522, DateTime(2026, 6, 21))!;

      expect((_utcMinutes(vSun.sunrise) - (3 * 60 + 47)).abs(), lessThanOrEqualTo(4));
      expect((_utcMinutes(vSun.sunset) - (19 * 60 + 57)).abs(), lessThanOrEqualTo(4));
    });

    test('au-delà du cercle polaire en hiver, le soleil ne se lève pas : pas d\'heures', () {
      expect(sunTimes(78, 15, DateTime(2026, 12, 21)), isNull);
    });
  });

  group('thème horaire selon le soleil', () {
    test('sans lieu, 20 h et 7 h comme avant', () {
      expect(isDarkAt(DateTime(2026, 12, 21, 19, 59)), isFalse);
      expect(isDarkAt(DateTime(2026, 12, 21, 20)), isTrue);
      expect(isDarkAt(DateTime(2026, 12, 21, 6, 59)), isTrue);
    });

    test('avec le lieu, sombre avant le lever et après le coucher du jour', () {
      final vSun = sunTimes(paris.latitude, paris.longitude, DateTime(2026, 12, 21))!;

      expect(isDarkAt(vSun.sunrise.subtract(const Duration(minutes: 1)), pWhere: paris), isTrue);
      expect(isDarkAt(vSun.sunrise.add(const Duration(minutes: 1)), pWhere: paris), isFalse);
      expect(isDarkAt(vSun.sunset.subtract(const Duration(minutes: 1)), pWhere: paris), isFalse);
      expect(isDarkAt(vSun.sunset, pWhere: paris), isTrue);
    });

    test('le prochain changement est le lever, le coucher, ou le lever du lendemain', () {
      final vSun = sunTimes(paris.latitude, paris.longitude, DateTime(2026, 12, 21))!;
      final vBefore = vSun.sunrise.subtract(const Duration(minutes: 30));
      final vDay = vSun.sunrise.add(const Duration(hours: 1));
      final vNight = vSun.sunset.add(const Duration(minutes: 10));

      expect(untilNextThemeSwitch(vBefore, pWhere: paris), const Duration(minutes: 30));
      expect(untilNextThemeSwitch(vDay, pWhere: paris), vSun.sunset.difference(vDay));
      final vNext = sunTimes(paris.latitude, paris.longitude, DateTime(2026, 12, 22))!;
      expect(untilNextThemeSwitch(vNight, pWhere: paris), vNext.sunrise.difference(vNight));
    });

    test('un jour polaire retombe sur les heures fixes', () {
      const vPole = HouseLocation(label: 'Svalbard', latitude: 78, longitude: 15);

      expect(isDarkAt(DateTime(2026, 12, 21, 12), pWhere: vPole), isFalse);
      expect(isDarkAt(DateTime(2026, 12, 21, 21), pWhere: vPole), isTrue);
    });
  });
}
