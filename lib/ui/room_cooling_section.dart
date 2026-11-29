import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/cooling_forecast.dart';
import '../logic/reading.dart';
import 'units_scope.dart';

/// Températures proposées pour la simulation, en °C.
const coolingThresholds = [15.0, 16.0, 17.0, 18.0];

/// « Si le chauffage s'arrêtait maintenant » : en combien de temps la pièce passerait sous une
/// température choisie, d'après sa vitesse de refroidissement mesurée.
class RoomCoolingSection extends StatefulWidget {
  const RoomCoolingSection({super.key, required this.readings, required this.now});

  /// Relevés d'un capteur de la pièce, dans l'ordre du temps.
  final List<Reading> readings;
  final DateTime now;

  @override
  State<RoomCoolingSection> createState() => _RoomCoolingSectionState();
}

class _RoomCoolingSectionState extends State<RoomCoolingSection> {
  var _threshold = 16.0;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vForecast = coolingForecast(widget.readings, _threshold, widget.now);
    if (widget.readings.isEmpty) {
      return const SizedBox.shrink();
    }
    final vTime = DateFormat.Hm(Localizations.localeOf(pContext).toString());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vTexts.coolingTitle, style: vTheme.titleMedium),
        Wrap(
          spacing: 8,
          children: [
            for (final vValue in coolingThresholds)
              ChoiceChip(
                key: Key('cooling-${vValue.round()}'),
                label: Text(vUnits.temp(vValue)),
                selected: _threshold == vValue,
                onSelected: (_) => setState(() => _threshold = vValue),
              ),
          ],
        ),
        if (vForecast == null)
          Text(vTexts.coolingNone, key: const Key('cooling-none'))
        else if (vForecast.alreadyBelow)
          Text(
            vTexts.coolingAlready(vUnits.temp(_threshold)),
            key: const Key('cooling-result'),
          )
        else if (vForecast.tooLong)
          Text(vTexts.coolingLong(vUnits.temp(_threshold)), key: const Key('cooling-result'))
        else
          Text(
            vTexts.coolingResult(
              vUnits.temp(_threshold),
              _duration(vTexts, vForecast.hours),
              vTime.format(
                widget.now.add(Duration(minutes: (vForecast.hours * 60).round())),
              ),
            ),
            key: const Key('cooling-result'),
          ),
        if (vForecast != null)
          Text(vTexts.coolingNote(vForecast.minutesPerDegree), style: vTheme.bodySmall),
      ],
    );
  }

  static String _duration(AppLocalizations pTexts, double pHours) {
    final vMinutes = (pHours * 60).round();

    return pTexts.coolingDuration(vMinutes ~/ 60, vMinutes % 60);
  }
}
