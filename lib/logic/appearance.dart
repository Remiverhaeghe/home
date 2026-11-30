/// Réglages d'affichage : thème clair, sombre ou celui du téléphone, et taille du texte.
library;

import 'dart:convert';

import 'house.dart';
import 'sun_times.dart';
import 'units.dart';

/// Le thème « horaire » suit l'heure : clair le jour, sombre la nuit.
enum ThemeChoice { system, light, dark, schedule }

/// Heures où le thème horaire passe au sombre (à 20 h) puis au clair (à 7 h).
const scheduleDarkFrom = 20;
const scheduleDarkUntil = 7;

/// Vrai quand le thème horaire est sombre à cet instant : de la tombée de la nuit au lever du soleil
/// à la maison quand son lieu est connu, sinon de 20 h à 7 h.
bool isDarkAt(DateTime pNow, {HouseLocation? pWhere}) {
  final vSun = _sunToday(pNow, pWhere);
  if (vSun == null) {
    return pNow.hour >= scheduleDarkFrom || pNow.hour < scheduleDarkUntil;
  }

  return pNow.isBefore(vSun.sunrise) || !pNow.isBefore(vSun.sunset);
}

SunTimes? _sunToday(DateTime pNow, HouseLocation? pWhere) => pWhere == null
    ? null
    : sunTimes(pWhere.latitude, pWhere.longitude, DateTime(pNow.year, pNow.month, pNow.day));

/// Temps avant le prochain changement du thème horaire.
Duration untilNextThemeSwitch(DateTime pNow, {HouseLocation? pWhere}) {
  final vSun = _sunToday(pNow, pWhere);
  if (vSun != null) {
    if (pNow.isBefore(vSun.sunrise)) {
      return vSun.sunrise.difference(pNow);
    }
    if (pNow.isBefore(vSun.sunset)) {
      return vSun.sunset.difference(pNow);
    }
    final vTomorrow = sunTimes(
      pWhere!.latitude,
      pWhere.longitude,
      DateTime(pNow.year, pNow.month, pNow.day + 1),
    );
    if (vTomorrow != null) {
      return vTomorrow.sunrise.difference(pNow);
    }
  }
  final vNext = isDarkAt(pNow)
      ? DateTime(
          pNow.year,
          pNow.month,
          pNow.hour >= scheduleDarkFrom ? pNow.day + 1 : pNow.day,
          scheduleDarkUntil,
        )
      : DateTime(pNow.year, pNow.month, pNow.day, scheduleDarkFrom);

  return vNext.difference(pNow);
}

/// Langue des textes ; le français reste celle de départ.
enum AppLanguage { french, english }

extension AppLanguageCode on AppLanguage {
  String get code => this == AppLanguage.english ? 'en' : 'fr';
}

/// Facteurs de taille du texte proposés : normale, grande, très grande, maximale.
const textScales = [1.0, 1.15, 1.3, 1.5];

class AppearanceSettings {
  const AppearanceSettings({
    this.theme = ThemeChoice.dark,
    this.textScale = 1.0,
    this.temperatureUnit = TemperatureUnit.celsius,
    this.language = AppLanguage.french,
    this.clock12h = false,
    this.highContrast = false,
  });

  final ThemeChoice theme;

  /// Un des [textScales].
  final double textScale;

  /// Unité d'affichage des températures (les données restent en °C).
  final TemperatureUnit temperatureUnit;

  final AppLanguage language;

  /// Heures affichées sur 12 h (« 6:30 PM ») plutôt que sur 24 h.
  final bool clock12h;

  /// Couleurs à fort contraste : fond et texte poussés au noir et au blanc, contours visibles.
  final bool highContrast;

  AppearanceSettings copyWith({
    ThemeChoice? theme,
    double? textScale,
    TemperatureUnit? temperatureUnit,
    AppLanguage? language,
    bool? clock12h,
    bool? highContrast,
  }) => AppearanceSettings(
    theme: theme ?? this.theme,
    textScale: textScale ?? this.textScale,
    temperatureUnit: temperatureUnit ?? this.temperatureUnit,
    language: language ?? this.language,
    clock12h: clock12h ?? this.clock12h,
    highContrast: highContrast ?? this.highContrast,
  );
}

/// Fichier `apparence.json`, version 1.
String appearanceJson(AppearanceSettings pSettings) => jsonEncode({
  'version': 1,
  'theme': pSettings.theme.name,
  'textScale': pSettings.textScale,
  'temperatureUnit': pSettings.temperatureUnit.name,
  'language': pSettings.language.name,
  'clock12h': pSettings.clock12h,
  'highContrast': pSettings.highContrast,
});

/// Relit le fichier ; une valeur inconnue ou un fichier abîmé redonnent les réglages de départ.
AppearanceSettings parseAppearance(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return const AppearanceSettings();
  }
  if (vRoot is! Map<String, dynamic> || vRoot['version'] != 1) {
    return const AppearanceSettings();
  }
  final vThemeName = vRoot['theme'];
  final vTheme = ThemeChoice.values.where((pChoice) => pChoice.name == vThemeName);
  final vScale = vRoot['textScale'];
  final vUnitName = vRoot['temperatureUnit'];
  final vLanguageName = vRoot['language'];
  final vLanguage = AppLanguage.values.where((pLanguage) => pLanguage.name == vLanguageName);
  final vUnit = TemperatureUnit.values.where((pUnit) => pUnit.name == vUnitName);

  return AppearanceSettings(
    theme: vTheme.isEmpty ? ThemeChoice.dark : vTheme.first,
    textScale: vScale is num && textScales.contains(vScale.toDouble()) ? vScale.toDouble() : 1.0,
    temperatureUnit: vUnit.isEmpty ? TemperatureUnit.celsius : vUnit.first,
    language: vLanguage.isEmpty ? AppLanguage.french : vLanguage.first,
    clock12h: vRoot['clock12h'] == true,
    highContrast: vRoot['highContrast'] == true,
  );
}
