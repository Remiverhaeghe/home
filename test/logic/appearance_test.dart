import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:home/logic/appearance.dart';
import 'package:home/logic/units.dart';

void main() {
  test('les réglages de départ gardent le thème sombre et le texte normal', () {
    const vSettings = AppearanceSettings();

    expect(vSettings.theme, ThemeChoice.dark);
    expect(vSettings.textScale, 1.0);
  });

  test('le fichier garde le thème et la taille du texte', () {
    final vBack = parseAppearance(
      appearanceJson(const AppearanceSettings(theme: ThemeChoice.light, textScale: 1.3)),
    );

    expect(vBack.theme, ThemeChoice.light);
    expect(vBack.textScale, 1.3);
  });

  test('un fichier abîmé ou une valeur inconnue redonnent les réglages de départ', () {
    expect(parseAppearance('pas du json').theme, ThemeChoice.dark);
    expect(parseAppearance('{"version":2,"theme":"light"}').theme, ThemeChoice.dark);
    final vOdd = parseAppearance('{"version":1,"theme":"rose","textScale":9}');

    expect(vOdd.theme, ThemeChoice.dark);
    expect(vOdd.textScale, 1.0);
  });

  test('copyWith ne change que ce qui est demandé', () {
    final vSettings = const AppearanceSettings().copyWith(textScale: 1.5);

    expect(vSettings.theme, ThemeChoice.dark);
    expect(vSettings.textScale, 1.5);
  });

  test('horloge 12 h et contraste élevé sont gardés dans le fichier, éteints au départ', () {
    expect(const AppearanceSettings().clock12h, isFalse);
    expect(const AppearanceSettings().highContrast, isFalse);

    final vBack = parseAppearance(
      appearanceJson(const AppearanceSettings(clock12h: true, highContrast: true)),
    );

    expect(vBack.clock12h, isTrue);
    expect(vBack.highContrast, isTrue);
    expect(parseAppearance('{"version":1,"clock12h":"oui"}').clock12h, isFalse);
  });

  test('un fichier sans les nouveaux réglages les laisse éteints', () {
    final vOld = parseAppearance('{"version":1,"theme":"light"}');

    expect(vOld.clock12h, isFalse);
    expect(vOld.highContrast, isFalse);
  });

  test('une seule mise en forme de l\'heure : 24 h ou 12 h', () async {
    await initializeDateFormatting();
    final vEvening = DateTime(2026, 12, 1, 18, 30);

    expect(Units().time(vEvening), '18:30');
    final vTwelve = Units(clock12h: true, pLocale: 'en').time(vEvening);

    expect(vTwelve, startsWith('6:30'));
    expect(vTwelve, endsWith('PM'));
  });

  test('le thème horaire est sombre de 20 h à 7 h', () {
    expect(isDarkAt(DateTime(2026, 11, 29, 19, 59)), isFalse);
    expect(isDarkAt(DateTime(2026, 11, 29, 20)), isTrue);
    expect(isDarkAt(DateTime(2026, 11, 29, 3)), isTrue);
    expect(isDarkAt(DateTime(2026, 11, 29, 6, 59)), isTrue);
    expect(isDarkAt(DateTime(2026, 11, 29, 7)), isFalse);
  });

  test('le prochain changement de thème tombe à 7 h ou à 20 h, jusqu\'au lendemain', () {
    expect(untilNextThemeSwitch(DateTime(2026, 11, 29, 12)), const Duration(hours: 8));
    expect(untilNextThemeSwitch(DateTime(2026, 11, 29, 22)), const Duration(hours: 9));
    expect(untilNextThemeSwitch(DateTime(2026, 11, 29, 5)), const Duration(hours: 2));
    // Dernier jour du mois : le lendemain est le 1er
    expect(untilNextThemeSwitch(DateTime(2026, 11, 30, 21)), const Duration(hours: 10));
  });

  test('le thème horaire se garde dans le fichier', () {
    final vBack = parseAppearance(
      appearanceJson(const AppearanceSettings(theme: ThemeChoice.schedule)),
    );

    expect(vBack.theme, ThemeChoice.schedule);
  });
}
