/// Unités d'affichage des températures. Le code garde toujours des °C ; la conversion se fait
/// seulement au moment d'écrire le texte.
library;

import 'package:intl/intl.dart';

enum TemperatureUnit { celsius, fahrenheit }

class Units {
  Units({this.temperature = TemperatureUnit.celsius, this.clock12h = false, String pLocale = 'fr'})
    : _locale = pLocale,
      _number = NumberFormat('0.0', pLocale),
      _compact = NumberFormat('0.#', pLocale);

  final TemperatureUnit temperature;
  final NumberFormat _number;
  final NumberFormat _compact;
  final String _locale;

  /// Heures sur 12 h plutôt que sur 24 h.
  final bool clock12h;

  /// Code de langue des textes (« fr » ou « en »).
  String get locale => _locale;

  bool get isFahrenheit => temperature == TemperatureUnit.fahrenheit;

  String get symbol => isFahrenheit ? '°F' : '°C';

  /// Une température en °C exprimée dans l'unité choisie.
  double fromCelsius(double pCelsius) => isFahrenheit ? pCelsius * 9 / 5 + 32 : pCelsius;

  /// Une température saisie dans l'unité choisie, ramenée en °C.
  double toCelsius(double pDisplayed) => isFahrenheit ? (pDisplayed - 32) * 5 / 9 : pDisplayed;

  /// Un écart de température en °C : seul le facteur change, pas le décalage de 32.
  double deltaFromCelsius(double pCelsius) => isFahrenheit ? pCelsius * 9 / 5 : pCelsius;

  /// « 21,5 °C » ou « 70,7 °F ».
  String temp(double pCelsius) => '${_number.format(fromCelsius(pCelsius))} $symbol';

  /// Comme [temp] sans décimale inutile : « 21 °C » ou « 21,5 °C ».
  String tempCompact(double pCelsius) => '${_compact.format(fromCelsius(pCelsius))} $symbol';

  /// L'heure d'un instant (« 18:30 » ou « 6:30 PM »), le seul endroit où l'appli la met en forme.
  String time(DateTime pAt) =>
      (clock12h ? DateFormat.jm(_locale) : DateFormat.Hm(_locale)).format(pAt);

  /// Le nombre seul, pour un curseur.
  String tempNumber(double pCelsius) => _number.format(fromCelsius(pCelsius));

  /// « +1,5 °C » ou « -0,8 °C » : un écart avec son signe.
  String delta(double pCelsius) {
    final vValue = deltaFromCelsius(pCelsius);

    return '${vValue >= 0 ? '+' : ''}${_number.format(vValue)} $symbol';
  }

  /// Un texte enregistré avec des températures en °C (« consigne 21,0 °C »), réécrit dans l'unité
  /// choisie. Sans effet en °C. Sert aux journaux, dont la phrase est fixée à l'enregistrement.
  String convertTemperatures(String pText) {
    if (!isFahrenheit) {
      return pText;
    }

    return pText.replaceAllMapped(_celsiusInText, (pMatch) {
      final vValue = double.tryParse(pMatch[1]!.replaceAll(',', '.'));

      return vValue == null ? pMatch[0]! : temp(vValue);
    });
  }
}

/// « 21,0 °C » ou « -3,5 °C » dans une phrase enregistrée.
final _celsiusInText = RegExp(r'(-?\d+(?:[.,]\d+)?) °C');
