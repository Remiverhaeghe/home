import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../logic/moon_phase.dart';
import '../logic/outdoor_now.dart';
import '../logic/sky_effect.dart';
import '../logic/sun_arc.dart';
import '../logic/sun_times.dart';
import 'dashboard_title.dart';
import 'sky_painter.dart';

export 'sky_painter.dart' show skyColors;

/// Lever et coucher du soleil du jour, avec un schéma où le soleil avance au fil de l'heure dans un
/// ciel qui change : bleu le jour, chaud à l'aube et au crépuscule, étoilé la nuit. Les heures
/// viennent des seules coordonnées de la maison, sans réseau.
/// Animation du ciel (nuages le jour, étoiles qui scintillent et étoile filante la nuit). Éteinte
/// dans les tests, où une animation sans fin empêche `pumpAndSettle` de se terminer ; l'appli la
/// coupe aussi quand le téléphone demande de réduire les animations.
bool skyAnimationEnabled = true;

/// Durée d'un tour de l'animation du ciel.
const skyLoop = Duration(seconds: 40);

class DashboardSunCard extends StatefulWidget {
  const DashboardSunCard({
    super.key,
    required this.location,
    this.clock = DateTime.now,
    this.bare = false,
    this.conditions,
  });

  final HouseLocation? location;

  /// Météo du moment : le ciel montre la pluie, la neige, le gel, le vent, l'orage ou la brume.
  final OutdoorNow? conditions;
  final DateTime Function() clock;

  /// Sans cadre : la carte « Aujourd'hui » la range avec le saint et la météo.
  final bool bare;

  @override
  State<DashboardSunCard> createState() => _DashboardSunCardState();
}

class _DashboardSunCardState extends State<DashboardSunCard> with SingleTickerProviderStateMixin {
  Timer? _timer;
  late DateTime _now = widget.clock();
  late final AnimationController _sky = AnimationController(vsync: this, duration: skyLoop);

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() => _now = widget.clock());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final vMotion = skyAnimationEnabled && !MediaQuery.disableAnimationsOf(context);
    if (vMotion && !_sky.isAnimating) {
      unawaited(_sky.repeat());
    } else if (!vMotion && _sky.isAnimating) {
      _sky.stop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sky.dispose();
    super.dispose();
  }

  /// La phase de la lune et la part du disque éclairée.
  Widget _moonLine(AppLocalizations pTexts, ThemeData pTheme, String pLocale) {
    final vMoon = moonPhase(_now);

    return Row(
      key: const Key('dash-moon'),
      children: [
        const Icon(Icons.nightlight_outlined, size: 16),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pTexts.dashMoon(moonPhaseLabel(pTexts, vMoon.name), (vMoon.fraction * 100).round()),
                style: pTheme.textTheme.bodySmall,
              ),
              if (vMoon.name != MoonPhaseName.fullMoon)
                Text(
                  pTexts.dashMoonNext(DateFormat.MMMEd(pLocale).format(nextFullMoon(_now))),
                  key: const Key('dash-moon-next'),
                  style: pTheme.textTheme.bodySmall,
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);
    final vLocation = widget.location;
    final vTimes = vLocation == null
        ? null
        : sunTimes(vLocation.latitude, vLocation.longitude, _now);
    final vHour = DateFormat.Hm(Localizations.localeOf(pContext).toString());

    return dashCard(
      pKey: const Key('dash-sun'),
      pBare: widget.bare,
      pChild: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DashboardTitle(
            icon: vTimes == null || (_now.isAfter(vTimes.sunrise) && _now.isBefore(vTimes.sunset))
                ? Icons.wb_sunny
                : Icons.nightlight_round,
            iconKey: const Key('dash-sun-icon'),
            text: vTexts.dashSunTitle,
          ),
          const SizedBox(height: 8),
          if (vLocation == null)
            Row(
              children: [
                Icon(
                  Icons.location_off,
                  size: 18,
                  color: Theme.of(pContext).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(vTexts.dashSunNoLocation, key: const Key('dash-sun-nolocation')),
                ),
              ],
            )
          else if (vTimes == null)
            Text(vTexts.dashSunNone)
          else ...[
            SizedBox(
              height: 110,
              // Schéma décoratif : le lever, le coucher et la durée du jour sont écrits dessous
              child: ExcludeSemantics(
                child: RepaintBoundary(
                  child: CustomPaint(
                    key: const Key('dash-sun-sky'),
                    size: Size.infinite,
                    painter: SkyPainter(
                      progress: sunProgress(vTimes, _now),
                      before: _now.isBefore(vTimes.sunrise),
                      sky: _sky,
                      effects: skyEffectsOf(widget.conditions),
                      moon: moonPhase(_now),
                      twilight: twilightOf(vTimes, _now),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Pictogrammes et heures seules ; la phrase complète reste pour le lecteur d'écran
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 4,
              children: [
                _SunFact(
                  key: const Key('dash-rise'),
                  icon: Icons.wb_twilight,
                  value: vHour.format(vTimes.sunrise),
                  label: vTexts.dashSunrise(vHour.format(vTimes.sunrise)),
                ),
                _SunFact(
                  key: const Key('dash-set'),
                  icon: Icons.nights_stay_outlined,
                  value: vHour.format(vTimes.sunset),
                  label: vTexts.dashSunset(vHour.format(vTimes.sunset)),
                ),
                _SunFact(
                  key: const Key('dash-day-length'),
                  icon: Icons.light_mode_outlined,
                  value: vTexts.dashDayLengthShort(
                    dayLength(vTimes).inHours,
                    (dayLength(vTimes).inMinutes % 60).toString().padLeft(2, '0'),
                  ),
                  label: vTexts.dashDayLength(
                    dayLength(vTimes).inHours,
                    dayLength(vTimes).inMinutes % 60,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _moonLine(vTexts, vTheme, Localizations.localeOf(pContext).toString()),
          ],
        ],
      ),
    );
  }
}

String moonPhaseLabel(AppLocalizations pTexts, MoonPhaseName pName) => switch (pName) {
  MoonPhaseName.newMoon => pTexts.dashMoonNew,
  MoonPhaseName.waxingCrescent => pTexts.dashMoonWaxingCrescent,
  MoonPhaseName.firstQuarter => pTexts.dashMoonFirstQuarter,
  MoonPhaseName.waxingGibbous => pTexts.dashMoonWaxingGibbous,
  MoonPhaseName.fullMoon => pTexts.dashMoonFull,
  MoonPhaseName.waningGibbous => pTexts.dashMoonWaningGibbous,
  MoonPhaseName.lastQuarter => pTexts.dashMoonLastQuarter,
  MoonPhaseName.waningCrescent => pTexts.dashMoonWaningCrescent,
};

/// Durée de l'aube et du crépuscule.
const twilightSpan = Duration(minutes: 40);

/// 0 en plein jour et en pleine nuit, puis jusqu'à 1 au lever et au coucher du soleil, en
/// redescendant sur [twilightSpan] : le ciel passe du bleu nuit au violet et à l'orange.
double twilightOf(SunTimes pTimes, DateTime pNow) {
  // Écart au lever ou au coucher le plus proche, de part et d'autre
  final vRise = pNow.difference(pTimes.sunrise).abs();
  final vSet = pNow.difference(pTimes.sunset).abs();
  final vGap = vRise < vSet ? vRise : vSet;

  return (1 - vGap.inSeconds / twilightSpan.inSeconds).clamp(0.0, 1.0);
}

/// Un pictogramme et sa valeur (heure, durée), lus en entier par le lecteur d'écran.
class _SunFact extends StatelessWidget {
  const _SunFact({super.key, required this.icon, required this.value, required this.label});

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext pContext) => Tooltip(
    message: label,
    child: Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: Theme.of(pContext).colorScheme.primary),
          const SizedBox(width: 4),
          Text(value),
        ],
      ),
    ),
  );
}
