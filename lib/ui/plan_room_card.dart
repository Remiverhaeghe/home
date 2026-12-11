import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/ac_units.dart';
import '../logic/boost.dart';
import '../logic/comfort.dart';
import '../logic/units.dart';
import 'units_scope.dart';

/// Pas de réglage d'une température souhaitée, en °C.
const _step = 0.5;

/// Carte d'une pièce : ses températures souhaitées par profil, le coup de chaud et le planning.
class RoomCard extends StatelessWidget {
  const RoomCard({
    super.key,
    required this.unit,
    required this.targets,
    required this.texts,
    required this.units,
    required this.profileName,
    required this.onChange,
    required this.onSchedule,
    required this.onBoost,
    required this.boostUntil,
    this.onTimers,
    this.inPlan = true,
    this.heldUntil,
    this.scheduleEmpty = false,
    this.onRestoreSchedule,
    this.lastDecision,
    this.heatingLine,
  });

  /// Dernière commande du plan sur cette clim (heure, réglage et raison), null s'il n'y en a pas.
  final String? lastDecision;

  /// Prochain départ du chauffage avant la plage de confort, null sans temps de chauffe mesuré.
  final String? heatingLine;

  /// Fin de la pause du plan après un réglage manuel, si elle court encore.
  final DateTime? heldUntil;

  /// Faux quand la clim n'a pas de pièce : le plan ne la commande pas.
  final bool inPlan;

  /// Vrai quand la pièce n'a aucune plage : elle reste au profil Éco en permanence.
  final bool scheduleEmpty;

  /// Remet le planning de départ (confort de jour, nuit le reste du temps).
  final VoidCallback? onRestoreSchedule;

  /// Ouvre les programmations horaires de la clim ; null sans stockage.
  final VoidCallback? onTimers;

  final AcUnit unit;
  final RoomTargets targets;
  final AppLocalizations texts;
  final Units units;
  final String Function(ProfileKind) profileName;
  final void Function(ProfileKind, double) onChange;
  final VoidCallback onSchedule;
  final VoidCallback onBoost;

  /// Fin du coup de chaud en cours, null s'il n'y en a pas.
  final DateTime? boostUntil;

  TextStyle? _small(BuildContext pContext) => Theme.of(pContext).textTheme.bodySmall;

  @override
  Widget build(BuildContext pContext) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(unit.name, style: Theme.of(pContext).textTheme.titleMedium),
          if (heldUntil != null)
            Text(
              texts.roomHeldUntil(TimeOfDay.fromDateTime(heldUntil!).format(pContext)),
              style: Theme.of(pContext).textTheme.bodySmall,
            ),
          if (heatingLine != null)
            Text(heatingLine!, key: Key('room-heating-${unit.host}'), style: _small(pContext)),
          if (lastDecision != null)
            Text(lastDecision!, key: Key('room-decision-${unit.host}'), style: _small(pContext)),
          if (!inPlan)
            Text(texts.roomNotInPlan, style: Theme.of(pContext).textTheme.bodySmall)
          else if (scheduleEmpty) ...[
            Text(
              texts.roomScheduleEmpty(units.temp(targets.of(ProfileKind.eco))),
              style: Theme.of(pContext).textTheme.bodySmall,
            ),
            if (onRestoreSchedule != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: onRestoreSchedule,
                  child: Text(texts.roomScheduleRestore),
                ),
              ),
          ],
          for (final vProfile in ProfileKind.values)
            Row(
              children: [
                Expanded(
                  child: Text(
                    texts.planTarget(profileName(vProfile), units.temp(targets.of(vProfile))),
                  ),
                ),
                IconButton(
                  tooltip: texts.planLower(profileName(vProfile)),
                  icon: const Icon(Icons.remove),
                  onPressed: () => onChange(vProfile, -_step),
                ),
                IconButton(
                  tooltip: texts.planRaise(profileName(vProfile)),
                  icon: const Icon(Icons.add),
                  onPressed: () => onChange(vProfile, _step),
                ),
              ],
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onBoost,
              icon: const Icon(Icons.hot_tub_outlined),
              label: Text(
                boostUntil == null
                    ? (isBathroom(unit.name) ? texts.boostOpen : texts.boostOpenOther)
                    : texts.boostActive(UnitsScope.of(pContext).time(boostUntil!)),
              ),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onSchedule,
              icon: const Icon(Icons.calendar_month),
              label: Text(texts.scheduleOpen),
            ),
          ),
          if (onTimers != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onTimers,
                icon: const Icon(Icons.alarm),
                label: Text(texts.timersOpen),
              ),
            ),
        ],
      ),
    ),
  );
}
