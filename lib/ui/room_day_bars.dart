import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heat_field.dart';
import '../logic/room_day_dial.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Couleur du liseré du jour, entre lever et coucher du soleil.
const dayBarsSunColor = Color(0xFFFFB300);

/// Couleur du liseré des heures creuses.
const dayBarsCheapColor = Color(0xFF43A047);

/// Les 24 dernières heures d'une pièce en 24 barres, minuit à gauche : plus la barre est haute et
/// chaude, plus il faisait chaud cette heure-là. Le plus bas et le plus haut sont écrits au-dessus
/// avec leur heure, l'heure en cours est cerclée, le jour et les heures creuses sont deux liserés
/// sous les barres.
class RoomDayBars extends StatelessWidget {
  const RoomDayBars({super.key, required this.dial, this.marks});

  final DayDial dial;

  /// Heures creuses et soleil ; sans eux, seules les barres sont dessinées.
  final DialMarks? marks;

  /// Hauteur de la zone des barres.
  static const barsHeight = 72.0;

  /// Hauteur d'une barre à la température la plus basse de la journée.
  static const barMin = 14.0;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);
    final vTheme = Theme.of(pContext);
    final vLow = dial.lowest;
    final vHigh = dial.highest;
    if (vLow == null || vHigh == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(vTexts.roomDialEmpty, key: const Key('room-day-bars')),
      );
    }
    final vMarks = marks != null && !marks!.isEmpty ? marks : null;

    return Semantics(
      label: vTexts.roomDialLabel(vUnits.temp(vLow), vUnits.temp(vHigh)),
      excludeSemantics: true,
      child: Column(
        key: const Key('room-day-bars'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: _Extreme(
                  key: const Key('day-lowest'),
                  icon: Icons.arrow_downward,
                  color: vTheme.colorScheme.primary,
                  text: vTexts.roomDayAt(vUnits.temp(vLow), dial.lowestHour!),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: _Extreme(
                  key: const Key('day-highest'),
                  icon: Icons.arrow_upward,
                  color: HomeColors.of(pContext).temperature,
                  text: vTexts.roomDayAt(vUnits.temp(vHigh), dial.highestHour!),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: barsHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var vHour = 0; vHour < 24; vHour++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: _Bar(
                        height: barHeight(dial.hours[vHour], vLow, vHigh),
                        temp: dial.hours[vHour],
                        now: vHour == dial.currentHour,
                        empty: vTheme.colorScheme.surfaceContainerHighest,
                        outline: vTheme.colorScheme.onSurface,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (vMarks != null) ...[
            const SizedBox(height: 4),
            if (vMarks.hasSun)
              _Band(
                key: const Key('day-sun'),
                icon: Icons.wb_sunny_outlined,
                label: vTexts.legendDay,
                color: dayBarsSunColor,
                on: [for (var vHour = 0; vHour < 24; vHour++) _isDay(vMarks, vHour)],
              ),
            if (vMarks.hasCheap)
              _Band(
                key: const Key('day-cheap'),
                icon: Icons.bolt,
                label: vTexts.legendCheap,
                color: dayBarsCheapColor,
                on: vMarks.cheap,
              ),
          ],
          const SizedBox(height: 2),
          ExcludeSemantics(
            child: Row(
              key: const Key('day-hours'),
              children: [
                for (var vHour = 0; vHour < 24; vHour += 6)
                  Expanded(
                    child: Text(
                      vHour.toString().padLeft(2, '0'),
                      style: vTheme.textTheme.labelSmall?.copyWith(
                        color: vTheme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Vrai quand l'heure d'horloge [pHour] tombe entre lever et coucher du soleil.
  static bool _isDay(DialMarks pMarks, int pHour) {
    final vMiddle = pHour + 0.5;
    final vRise = pMarks.sunrise!;
    final vSet = pMarks.sunset!;

    return vRise <= vSet ? vMiddle >= vRise && vMiddle < vSet : vMiddle >= vRise || vMiddle < vSet;
  }

  /// Hauteur de la barre d'une heure : [barMin] à la température la plus basse, toute la zone à la
  /// plus haute ; une barre de milieu quand la température n'a pas bougé. Une heure sans relevé
  /// garde un trait.
  static double barHeight(double? pTemp, double pLow, double pHigh) {
    if (pTemp == null) {
      return 3;
    }
    if (pHigh - pLow < 0.05) {
      return (barsHeight + barMin) / 2;
    }

    return barMin + (pTemp - pLow) / (pHigh - pLow) * (barsHeight - barMin);
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.height,
    required this.temp,
    required this.now,
    required this.empty,
    required this.outline,
  });

  final double height;
  final double? temp;
  final bool now;
  final Color empty;
  final Color outline;

  @override
  Widget build(BuildContext pContext) => Align(
    alignment: Alignment.bottomCenter,
    child: Container(
      height: height,
      decoration: BoxDecoration(
        color: temp == null ? empty : Color(heatRampColor(temp!)),
        borderRadius: BorderRadius.circular(3),
        border: now ? Border.all(color: outline, width: 2) : null,
      ),
    ),
  );
}

/// Le plus bas ou le plus haut de la journée : une flèche, la température et l'heure.
class _Extreme extends StatelessWidget {
  const _Extreme({super.key, required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext pContext) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 18, color: color),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(pContext).textTheme.titleSmall,
        ),
      ),
    ],
  );
}

/// Liseré de 24 cases sous les barres, une icône au début : le jour ou les heures creuses.
class _Band extends StatelessWidget {
  const _Band({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.on,
  });

  final IconData icon;
  final String label;
  final Color color;
  final List<bool> on;

  @override
  Widget build(BuildContext pContext) => Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Row(
      children: [
        for (var vHour = 0; vHour < 24; vHour++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  color: on[vHour] ? color : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
        Tooltip(
          message: label,
          triggerMode: TooltipTriggerMode.tap,
          child: Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Icon(icon, size: 14, color: color, semanticLabel: label),
          ),
        ),
      ],
    ),
  );
}
