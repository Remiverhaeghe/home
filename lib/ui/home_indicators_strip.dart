import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/home_indicators.dart';
import 'units_scope.dart';

String indicatorLabel(AppLocalizations pTexts, HomeIndicator pKind) => switch (pKind) {
  HomeIndicator.coldest => pTexts.indicatorColdest,
  HomeIndicator.warmest => pTexts.indicatorWarmest,
  HomeIndicator.mostHumid => pTexts.indicatorMostHumid,
  HomeIndicator.average => pTexts.indicatorAverage,
  HomeIndicator.silent => pTexts.indicatorSilent,
  HomeIndicator.nextMin => pTexts.indicatorNextMin,
};

/// Les indicateurs choisis, en tête de la liste des capteurs : un petit bloc par chiffre.
class HomeIndicatorsStrip extends StatelessWidget {
  const HomeIndicatorsStrip({super.key, required this.values});

  final List<IndicatorValue> values;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;

    String shown(IndicatorValue pValue) {
      final vNumber = pValue.value;
      if (vNumber == null) {
        return vTexts.indicatorNone;
      }

      return switch (pValue.kind) {
        HomeIndicator.mostHumid => '${vNumber.round()} %',
        HomeIndicator.silent => vNumber.round().toString(),
        _ => vUnits.temp(vNumber),
      };
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final vValue in values)
            Card(
              key: Key('indicator-${vValue.kind.name}'),
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(indicatorLabel(vTexts, vValue.kind), style: vTheme.bodySmall),
                    Text(shown(vValue), style: vTheme.titleLarge),
                    if (vValue.sensor != null) Text(vValue.sensor!.title, style: vTheme.bodySmall),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
