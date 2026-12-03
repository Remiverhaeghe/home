import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/home_indicators.dart';
import '../logic/house.dart';
import '../logic/outdoor_now.dart';
import '../logic/reading.dart';
import '../logic/units.dart';
import '../state/weather_controller.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Icône du ciel ; la nuit, un ciel dégagé devient une lune.
IconData skyIcon(SkyKind pSky, {required bool pDay}) => switch (pSky) {
  SkyKind.clear => pDay ? Icons.wb_sunny : Icons.nightlight_round,
  SkyKind.partly => pDay ? Icons.wb_cloudy : Icons.cloud_queue,
  SkyKind.cloudy => Icons.cloud,
  SkyKind.fog => Icons.foggy,
  SkyKind.drizzle => Icons.grain,
  SkyKind.rain => Icons.water_drop,
  SkyKind.snow => Icons.cloudy_snowing,
  SkyKind.thunder => Icons.thunderstorm,
};

String skyLabel(AppLocalizations pTexts, SkyKind pSky) => switch (pSky) {
  SkyKind.clear => pTexts.dashSkyClear,
  SkyKind.partly => pTexts.dashSkyPartly,
  SkyKind.cloudy => pTexts.dashSkyCloudy,
  SkyKind.fog => pTexts.dashSkyFog,
  SkyKind.drizzle => pTexts.dashSkyDrizzle,
  SkyKind.rain => pTexts.dashSkyRain,
  SkyKind.snow => pTexts.dashSkySnow,
  SkyKind.thunder => pTexts.dashSkyThunder,
};

/// Moyenne des pièces dont le relevé est récent ; le dehors n'y entre pas.
({double temp, double humidity})? insideMean(List<Sensor> pSensors, House pHouse, DateTime pNow) {
  final vFresh = [
    for (final vSensor in pSensors)
      if (!pHouse.placeOf(vSensor.name).outdoor &&
          vSensor.last != null &&
          pNow.difference(vSensor.last!.at) <= indicatorFreshness)
        vSensor.last!,
  ];
  if (vFresh.isEmpty) {
    return null;
  }
  double mean(double Function(Reading) pValue) =>
      vFresh.map(pValue).reduce((pA, pB) => pA + pB) / vFresh.length;

  return (temp: mean((pReading) => pReading.temp), humidity: mean((pReading) => pReading.humidity));
}

/// Dehors : température, humidité, ciel, ressenti, vent, pluie, extrêmes du jour et écart avec
/// l'air de la maison, d'après la météo (désactivée au départ).
class DashboardOutsideCard extends StatelessWidget {
  const DashboardOutsideCard({
    super.key,
    required this.weather,
    required this.sensors,
    required this.house,
    required this.now,
  });

  final WeatherController? weather;
  final List<Sensor> sensors;
  final House house;
  final DateTime now;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vUnits = UnitsScope.of(pContext);
    final vWeather = weather;
    final vLast = vWeather == null || vWeather.readings.isEmpty ? null : vWeather.readings.last;
    final vNow = vWeather?.conditions;
    final vTemp = vNow?.temp ?? vLast?.temp;
    final vHumidity = vNow?.humidity ?? vLast?.humidity;
    final vInside = insideMean(sensors, house, now);
    final vGap = vTemp == null || vHumidity == null || vInside == null
        ? null
        : outdoorGap(
            pOutTemp: vTemp,
            pOutHumidity: vHumidity,
            pInTemp: vInside.temp,
            pInHumidity: vInside.humidity,
          );

    return Card(
      key: const Key('dash-outside'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(
              icon: vNow == null ? Icons.thermostat : skyIcon(vNow.sky, pDay: vNow.isDay),
              iconKey: const Key('dash-outside-icon'),
              text: vTexts.dashOutsideTitle,
            ),
            const SizedBox(height: 8),
            if (vWeather == null || !vWeather.enabled)
              Text(vTexts.dashWeatherOff)
            else if (vTemp == null || vHumidity == null)
              Text(vTexts.weatherNone)
            else ...[
              Text('${vUnits.temp(vTemp)} · ${vHumidity.round()} %', style: vTheme.headlineMedium),
              if (vNow != null)
                Text(
                  [
                    skyLabel(vTexts, vNow.sky),
                    if (vNow.apparent != null) vTexts.dashFeels(vUnits.temp(vNow.apparent!)),
                  ].join(' · '),
                  key: const Key('dash-outside-sky'),
                ),
              if (vNow != null) ..._details(vTexts, vUnits, vNow),
              if (vGap != null) ..._gap(vTexts, vUnits, vGap),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _details(AppLocalizations pTexts, Units pUnits, OutdoorNow pNow) {
    final vRain = _rainText(pTexts, pNow);
    final vLines = [
      if (pNow.tempMin != null && pNow.tempMax != null)
        (Icons.swap_vert, pTexts.dashRange(pUnits.temp(pNow.tempMin!), pUnits.temp(pNow.tempMax!))),
      if (pNow.windKmh != null)
        (
          Icons.air,
          pNow.windDegrees == null
              ? pTexts.dashWind(pNow.windKmh!.round())
              : pTexts.dashWindFrom(pNow.windKmh!.round(), compassPoint(pNow.windDegrees!)),
        ),
      ?(vRain == null ? null : (Icons.umbrella, vRain)),
    ];

    return [
      const SizedBox(height: 8),
      for (final (vIcon, vText) in vLines)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(
            children: [
              Icon(vIcon, size: 16),
              const SizedBox(width: 6),
              Expanded(child: Text(vText)),
            ],
          ),
        ),
    ];
  }

  String? _rainText(AppLocalizations pTexts, OutdoorNow pNow) {
    final vChance = pNow.rainChance;
    final vSum = pNow.rainSumMm;
    if (vChance == null && vSum == null) {
      return null;
    }
    if ((vSum ?? 0) < 0.1 && (vChance ?? 0) < 20) {
      return pTexts.dashNoRain;
    }
    final vMillimetres = (vSum ?? 0).toStringAsFixed(1);

    return vChance == null
        ? pTexts.dashRainSum(vMillimetres)
        : pTexts.dashRain(vChance.round(), vMillimetres);
  }

  List<Widget> _gap(AppLocalizations pTexts, Units pUnits, OutdoorGap pGap) => [
    const Divider(height: 24),
    Text(
      pTexts.dashGapTemp(pUnits.delta(pGap.tempDelta)),
      key: const Key('dash-outside-gap'),
    ),
    Text(
      switch (pGap.effect) {
        AirEffect.drier => pTexts.dashAirDrier,
        AirEffect.similar => pTexts.dashAirSimilar,
        AirEffect.wetter => pTexts.dashAirWetter,
      },
      key: const Key('dash-outside-air'),
    ),
  ];
}
