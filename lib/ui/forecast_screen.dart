import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/energy_insights.dart';
import '../logic/forecast_advice.dart';
import '../logic/month_forecast.dart';
import '../logic/outdoor_now.dart';
import '../logic/reading.dart';
import '../logic/solar_gain.dart';
import '../state/ac_controller.dart';
import '../state/pellet_controller.dart';
import '../state/weather_controller.dart';
import 'forecast_section.dart';
import 'units_scope.dart';

/// Conseils tirés des prévisions météo : chauffer plus tôt, gel, chaleur, moment pour aérer, poêle
/// ou clim, fin de mois corrigée. Sans météo autorisée ou sans réponse, l'écran le dit.
class ForecastScreen extends StatelessWidget {
  const ForecastScreen({
    super.key,
    required this.weather,
    required this.sensors,
    this.ac,
    this.pellet,
    this.clock = DateTime.now,
  });

  final WeatherController weather;

  /// Capteurs pris pour l'aération : le dernier relevé de chacun.
  final List<Sensor> sensors;
  final AcController? ac;
  final PelletController? pellet;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.forecastScreenTitle)),
      body: ListenableBuilder(
        listenable: weather,
        builder: (pContext, _) {
          if (!weather.enabled) {
            return _Message(vTexts.forecastOff, const Key('forecast-off'));
          }
          if (weather.forecast.isEmpty) {
            return _Message(vTexts.forecastEmpty, const Key('forecast-empty'));
          }
          final vLines = _lines(pContext, vTexts, clock());

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (vLines.isEmpty) Text(vTexts.adviceNothing, key: const Key('advice-nothing')),
              ...vLines,
              const SizedBox(height: 16),
              Text(
                vTexts.adviceAssumptions,
                style: Theme.of(pContext).textTheme.bodySmall,
                key: const Key('advice-assumptions'),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _lines(BuildContext pContext, AppLocalizations pTexts, DateTime pNow) {
    final vLocale = Localizations.localeOf(pContext).toString();
    final vOne = NumberFormat('0.0', vLocale);
    final vUnits = UnitsScope.of(pContext);
    final vMoney = NumberFormat('0.00', vLocale);
    final vDay = DateFormat.EEEE(vLocale);
    final vForecast = weather.forecast;
    final vArchive = weather.readings;
    final rLines = <Widget>[];
    Widget line(String pText, String pKey) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(pText, key: Key(pKey)),
    );

    final vPreheat = preheatAdvice(pForecast: vForecast, pArchive: vArchive, pNow: pNow);
    if (vPreheat != null) {
      rLines.add(
        line(
          pTexts.advicePreheat(
            vUnits.temp(vPreheat.forecastMin),
            vUnits.temp(vPreheat.usualMin),
            vPreheat.extraMinutes,
          ),
          'advice-preheat',
        ),
      );
    }
    for (final vFrost in frostAhead(vForecast, pNow)) {
      rLines.add(
        line(
          pTexts.adviceFrost(vDay.format(vFrost.day), vUnits.temp(vFrost.value)),
          'advice-frost',
        ),
      );
    }
    for (final vHot in hotDaysAhead(vForecast, pNow)) {
      rLines.add(
        line(pTexts.adviceHot(vDay.format(vHot.day), vUnits.temp(vHot.value)), 'advice-hot'),
      );
    }
    for (final vSensor in sensors) {
      final vLast = vSensor.last;
      final vWindow = vLast == null ? null : bestAiringHour(vForecast, vLast, pNow);
      if (vWindow != null) {
        rLines.add(
          line(
            pTexts.adviceAiring(
              vSensor.title,
              vWindow.at.hour,
              vOne.format(vWindow.outside),
              vOne.format(vWindow.inside),
            ),
            'advice-airing-${vSensor.name}',
          ),
        );
      }
    }
    for (final vSensor in sensors) {
      final vLast = vSensor.last;
      final vCooling = vLast == null ? null : bestCoolingHour(vForecast, vLast, pNow);
      if (vCooling != null) {
        rLines.add(
          line(
            pTexts.adviceCooling(
              vSensor.title,
              vCooling.at.hour,
              vUnits.temp(vCooling.outside),
              vUnits.temp(vCooling.inside),
            ),
            'advice-cooling-${vSensor.name}',
          ),
        );
      }
    }
    final vConditions = weather.conditions;
    if (vConditions != null) {
      final vSunHours = [
        ...vConditions.todayHours,
        for (final vForecastDay in vConditions.days) ...vForecastDay.hours,
      ];
      final vHeating = pellet?.state?.isOn ?? false;
      for (final vSensor in sensors) {
        final vLast = vSensor.last;
        final vSun = vLast == null
            ? null
            : sunGainAdvice(
                pHours: vSunHours,
                pNow: pNow,
                pRoomTemp: vLast.temp,
                pHeating: vHeating,
              );
        if (vSun == null) {
          continue;
        }
        final vRise = vUnits.delta(vSun.expectedRise);
        final vPeak = vSun.peakAt.hour;
        final vUntil = vSun.until.hour;
        rLines.add(
          line(switch (vSun.action) {
            SunAction.lowerHeating => pTexts.adviceSunLower(vSensor.title, vUntil, vPeak, vRise),
            SunAction.keepOff => pTexts.adviceSunKeepOff(vSensor.title, vUntil, vPeak, vRise),
            SunAction.shade => pTexts.adviceSunShade(vSensor.title, vUntil, vPeak, vRise),
          }, 'advice-sun-${vSensor.name}'),
        );
      }
    }
    final vPrices = pellet == null || ac == null ? null : fuelPrices(pellet!.runs, ac!.runs);
    final vHeat = stoveOrAc(vPrices, nextDayMean(vForecast, pNow));
    if (vHeat != null) {
      final vStove = vMoney.format(vHeat.stoveCost);
      final vAc = vMoney.format(vHeat.acCost);
      final vCop = vOne.format(vHeat.cop);
      rLines.add(
        line(
          vHeat.choice == HeatChoice.stove
              ? pTexts.adviceHeatStove(vStove, vAc, vCop)
              : pTexts.adviceHeatAc(vStove, vAc, vCop),
          'advice-heat',
        ),
      );
    }
    final vCorrected = ac == null ? null : _corrected(pNow, vArchive, vForecast);
    if (vCorrected != null) {
      rLines.add(
        line(
          pTexts.adviceMonthEnd(
            vMoney.format(vCorrected.projected),
            vOne.format(vCorrected.factor),
          ),
          'advice-month-end',
        ),
      );
    }

    return rLines;
  }

  CorrectedForecast? _corrected(DateTime pNow, List<Reading> pArchive, List<Reading> pForecast) {
    final vSpend = monthSpendSoFar(ac!, pellet, pNow);
    final vMonth = monthForecast(pClim: vSpend.clim, pStove: vSpend.stove, pNow: pNow);
    if (vMonth == null) {
      return null;
    }

    return correctedMonthEnd(
      pSpent: vMonth.spent,
      pDaysElapsed: vMonth.daysElapsed,
      pDaysInMonth: vMonth.daysInMonth,
      pArchive: pArchive,
      pForecast: pForecast,
      pNow: pNow,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, Key pKey) : super(key: pKey);

  final String text;

  @override
  Widget build(BuildContext pContext) =>
      Padding(padding: const EdgeInsets.all(24), child: Text(text));
}
