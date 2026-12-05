import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/outdoor_now.dart';
import 'package:home/logic/sky_effect.dart';

OutdoorNow _now(
  SkyKind pSky, {
  double pTemp = 10,
  double? pApparent,
  double? pWind,
  double? pRain,
  double? pSnow,
}) => OutdoorNow(
  sky: pSky,
  isDay: true,
  temp: pTemp,
  humidity: 70,
  apparent: pApparent,
  windKmh: pWind,
  rainMm: pRain,
  snowCm: pSnow,
);

void main() {
  test('sans conditions : un ciel sans effet', () {
    final vEffects = skyEffectsOf(null);

    expect(vEffects.active, isFalse);
    expect(vEffects.overcast, isFalse);
    expect(vEffects.light, 1);
  });

  test('pluie, bruine et orage donnent de la pluie ; l\'orage ajoute les éclairs', () {
    expect(skyEffectsOf(_now(SkyKind.rain)).rain, isTrue);
    expect(skyEffectsOf(_now(SkyKind.drizzle)).rain, isTrue);
    final vStorm = skyEffectsOf(_now(SkyKind.thunder));

    expect(vStorm.rain, isTrue);
    expect(vStorm.thunder, isTrue);
  });

  test('une pluie mesurée sous un ciel couvert fait tomber des gouttes', () {
    expect(skyEffectsOf(_now(SkyKind.cloudy, pRain: 0.4)).rain, isTrue);
    expect(skyEffectsOf(_now(SkyKind.cloudy, pRain: 0)).rain, isFalse);
  });

  test('la neige remplace la pluie', () {
    final vEffects = skyEffectsOf(_now(SkyKind.snow, pRain: 1));

    expect(vEffects.snow, isTrue);
    expect(vEffects.rain, isFalse);
    expect(skyEffectsOf(_now(SkyKind.cloudy, pSnow: 0.3)).snow, isTrue);
  });

  test('plus il tombe d\'eau, plus l\'intensité monte, dans ses bornes', () {
    final vLight = skyEffectsOf(_now(SkyKind.rain, pRain: 0.1)).intensity;
    final vHeavy = skyEffectsOf(_now(SkyKind.rain, pRain: 20)).intensity;

    expect(vHeavy, greaterThan(vLight));
    expect(vHeavy, 1);
    expect(skyEffectsOf(_now(SkyKind.drizzle)).intensity, lessThan(0.3));
  });

  test('gel : le ressenti ou la mesure à 1 °C et moins', () {
    expect(skyEffectsOf(_now(SkyKind.clear, pTemp: 0.5)).frost, isTrue);
    expect(skyEffectsOf(_now(SkyKind.clear, pTemp: 3, pApparent: -2)).frost, isTrue);
    expect(skyEffectsOf(_now(SkyKind.clear, pTemp: 6, pApparent: 4)).frost, isFalse);
  });

  test('vent à partir de 30 km/h', () {
    expect(skyEffectsOf(_now(SkyKind.clear, pWind: 29)).wind, isFalse);
    expect(skyEffectsOf(_now(SkyKind.clear, pWind: 30)).wind, isTrue);
  });

  test('brouillard, ciel couvert et lumière du soleil', () {
    expect(skyEffectsOf(_now(SkyKind.fog)).fog, isTrue);
    expect(skyEffectsOf(_now(SkyKind.cloudy)).overcast, isTrue);
    expect(skyEffectsOf(_now(SkyKind.partly)).overcast, isFalse);
    expect(
      skyEffectsOf(_now(SkyKind.rain)).light,
      lessThan(skyEffectsOf(_now(SkyKind.cloudy)).light),
    );
  });

  test('deux ciels identiques sont égaux', () {
    expect(skyEffectsOf(_now(SkyKind.rain)), skyEffectsOf(_now(SkyKind.rain)));
    expect(skyEffectsOf(_now(SkyKind.rain)).hashCode, skyEffectsOf(_now(SkyKind.rain)).hashCode);
    expect(skyEffectsOf(_now(SkyKind.rain)), isNot(skyEffectsOf(_now(SkyKind.snow))));
  });
}
