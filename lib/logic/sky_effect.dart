/// Ce que le ciel du tableau de bord doit montrer d'après la météo du moment : pluie, neige, brouillard,
/// orage, gel, vent. Données seules, le dessin est dans l'écran.
library;

import 'outdoor_now.dart';

/// Température (ressentie ou mesurée) en dessous de laquelle le ciel montre du gel.
const frostBelow = 1.0;

/// Vent à partir duquel des traits de vent passent dans le ciel, en km/h.
const windyFrom = 30.0;

class SkyEffects {
  const SkyEffects({
    this.sky = SkyKind.clear,
    this.rain = false,
    this.snow = false,
    this.fog = false,
    this.thunder = false,
    this.frost = false,
    this.wind = false,
    this.intensity = 0.5,
  });

  final SkyKind sky;
  final bool rain;
  final bool snow;
  final bool fog;
  final bool thunder;
  final bool frost;
  final bool wind;

  /// Force de la pluie ou de la neige, de 0,2 (faible) à 1 (forte).
  final double intensity;

  /// Ciel couvert : les nuages sont gris et le soleil voilé.
  bool get overcast => sky != SkyKind.clear && sky != SkyKind.partly;

  /// Part de lumière du soleil ou de la lune qui traverse les nuages.
  double get light => switch (sky) {
    SkyKind.clear => 1,
    SkyKind.partly => 0.85,
    SkyKind.cloudy => 0.5,
    SkyKind.fog => 0.4,
    _ => 0.3,
  };

  /// Quelque chose bouge dans le ciel en plus des nuages.
  bool get active => rain || snow || fog || thunder || frost || wind;

  @override
  bool operator ==(Object pOther) =>
      pOther is SkyEffects &&
      pOther.sky == sky &&
      pOther.rain == rain &&
      pOther.snow == snow &&
      pOther.fog == fog &&
      pOther.thunder == thunder &&
      pOther.frost == frost &&
      pOther.wind == wind &&
      pOther.intensity == intensity;

  @override
  int get hashCode => Object.hash(sky, rain, snow, fog, thunder, frost, wind, intensity);
}

double _strength(double? pAmount, double pPerUnit) =>
    (0.35 + (pAmount ?? 0) * pPerUnit).clamp(0.2, 1.0);

/// Effets du ciel pour les conditions du moment ; sans conditions, un ciel sans effet.
SkyEffects skyEffectsOf(OutdoorNow? pNow) {
  if (pNow == null) {
    return const SkyEffects();
  }
  final vSky = pNow.sky;
  final vSnow = vSky == SkyKind.snow || (pNow.snowCm ?? 0) > 0.05;
  final vRain =
      !vSnow &&
      (vSky == SkyKind.rain ||
          vSky == SkyKind.drizzle ||
          vSky == SkyKind.thunder ||
          (pNow.rainMm ?? 0) > 0.1);

  return SkyEffects(
    sky: vSky,
    rain: vRain,
    snow: vSnow,
    fog: vSky == SkyKind.fog,
    thunder: vSky == SkyKind.thunder,
    frost: (pNow.apparent ?? pNow.temp) <= frostBelow || pNow.temp <= frostBelow,
    wind: (pNow.windKmh ?? 0) >= windyFrom,
    intensity: vSnow
        ? _strength(pNow.snowCm, 0.5)
        : vSky == SkyKind.drizzle
        ? 0.25
        : _strength(pNow.rainMm, 0.25),
  );
}
