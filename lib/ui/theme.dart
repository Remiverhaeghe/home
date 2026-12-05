import 'package:flutter/material.dart';

/// Palette sombre de Home : fond ardoise, température en ambre, humidité en bleu.
@immutable
class HomeColors extends ThemeExtension<HomeColors> {
  const HomeColors({
    required this.temperature,
    required this.humidity,
    required this.good,
    required this.warning,
  });

  /// Température.
  final Color temperature;

  /// Humidité.
  final Color humidity;

  /// Air confortable.
  final Color good;

  /// Air sec ou humide.
  final Color warning;

  static const slate = HomeColors(
    temperature: Color(0xFFF2A65A),
    humidity: Color(0xFF5AB4E0),
    good: Color(0xFF6FCF97),
    warning: Color(0xFFEB8F6F),
  );

  /// Variante claire : mêmes teintes, assombries pour rester lisibles sur fond clair.
  static const paper = HomeColors(
    temperature: Color(0xFFB0600D),
    humidity: Color(0xFF16709E),
    good: Color(0xFF2B7F50),
    warning: Color(0xFFB84A25),
  );

  static HomeColors of(BuildContext pContext) => Theme.of(pContext).extension<HomeColors>()!;

  @override
  HomeColors copyWith({Color? temperature, Color? humidity, Color? good, Color? warning}) =>
      HomeColors(
        temperature: temperature ?? this.temperature,
        humidity: humidity ?? this.humidity,
        good: good ?? this.good,
        warning: warning ?? this.warning,
      );

  @override
  HomeColors lerp(HomeColors? pOther, double pT) {
    if (pOther == null) {
      return this;
    }

    return HomeColors(
      temperature: Color.lerp(temperature, pOther.temperature, pT)!,
      humidity: Color.lerp(humidity, pOther.humidity, pT)!,
      good: Color.lerp(good, pOther.good, pT)!,
      warning: Color.lerp(warning, pOther.warning, pT)!,
    );
  }
}

/// Teinte d'une température pour les icônes et les liserés : bleu par temps froid, vert vers 20 °C,
/// ambre puis orangé quand il fait chaud. Les repères sont fixes (12, 20 et 28 °C).
Color temperatureTone(double pCelsius) {
  const vCold = Color(0xFF5AB4E0);
  const vMild = Color(0xFF6FCF97);
  const vWarm = Color(0xFFF2A65A);
  const vHot = Color(0xFFEB6F5A);
  if (pCelsius <= 12) {
    return vCold;
  }
  if (pCelsius <= 20) {
    return Color.lerp(vCold, vMild, (pCelsius - 12) / 8)!;
  }
  if (pCelsius <= 28) {
    return Color.lerp(vMild, vWarm, (pCelsius - 20) / 8)!;
  }

  return Color.lerp(vWarm, vHot, ((pCelsius - 28) / 6).clamp(0.0, 1.0))!;
}

/// Thème de l'appli : sombre, pensé pour un écran regardé le soir, ou clair.
ThemeData buildTheme({Brightness pBrightness = Brightness.dark, bool pContrast = false}) {
  final vDark = pBrightness == Brightness.dark;
  final vBase = vDark
      ? const ColorScheme.dark(
          surface: Color(0xFF12161C),
          onSurface: Color(0xFFE6EAF0),
          surfaceContainerHigh: Color(0xFF1B222B),
          primary: Color(0xFFF2A65A),
          onPrimary: Color(0xFF2A1A08),
          secondary: Color(0xFF5AB4E0),
          error: Color(0xFFEB6F6F),
        )
      : const ColorScheme.light(
          surface: Color(0xFFF5F6F8),
          onSurface: Color(0xFF1B222B),
          surfaceContainerHigh: Color(0xFFFFFFFF),
          primary: Color(0xFFB0600D),
          onPrimary: Color(0xFFFFFFFF),
          secondary: Color(0xFF16709E),
          error: Color(0xFFB3261E),
        );
  // Contraste élevé : noir et blanc francs, la teinte d'accent est gardée
  final vScheme = !pContrast
      ? vBase
      : vBase.copyWith(
          surface: vDark ? Colors.black : Colors.white,
          onSurface: vDark ? Colors.white : Colors.black,
          surfaceContainerHigh: vDark ? const Color(0xFF14181D) : Colors.white,
        );

  return ThemeData(
    useMaterial3: true,
    colorScheme: vScheme,
    scaffoldBackgroundColor: vScheme.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: vScheme.surface,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        color: vScheme.onSurface,
        fontSize: 22,
        fontWeight: FontWeight.w600,
      ),
    ),
    cardTheme: CardThemeData(
      color: vScheme.surfaceContainerHigh,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: pContrast
            ? BorderSide(color: vScheme.onSurface, width: 1.5)
            : vDark
            ? BorderSide(color: vScheme.onSurface.withValues(alpha: 0.07))
            : const BorderSide(color: Color(0xFFD9DEE5)),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: BorderSide(color: vScheme.onSurface.withValues(alpha: 0.12)),
    ),
    dialogTheme: DialogThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      backgroundColor: vScheme.surfaceContainerHigh,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    extensions: [vDark ? HomeColors.slate : HomeColors.paper],
  );
}
