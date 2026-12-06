import 'dart:math';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/absence.dart';
import '../logic/boost.dart';
import '../logic/comfort.dart';
import '../logic/reading.dart';
import '../logic/night_check.dart';
import '../logic/scenarios.dart';
import '../logic/schedule_tools.dart';
import '../state/pellet_controller.dart';
import '../state/plan_controller.dart';
import '../state/quick_actions.dart';
import '../state/relay_controller.dart';
import '../storage/background_files.dart';
import 'plan_airing_chip.dart';
import 'wake_dialog.dart';

/// Choix du jour de retour, remplaçable dans les tests.
typedef ReturnDayPicker = Future<DateTime?> Function(BuildContext pContext);

Future<DateTime?> pickReturnDay(BuildContext pContext) {
  final vTomorrow = DateUtils.dateOnly(DateTime.now()).add(const Duration(days: 1));

  return showDatePicker(
    context: pContext,
    helpText: AppLocalizations.of(pContext).planScenarioReturnDay,
    firstDate: vTomorrow,
    lastDate: vTomorrow.add(const Duration(days: 365)),
  );
}

/// Trois gestes pour le quotidien : partir (hors gel, poêle arrêté), revenir, et basculer le
/// télétravail d'aujourd'hui.
class ScenariosSection extends StatelessWidget {
  const ScenariosSection({
    super.key,
    required this.plan,
    required this.clock,
    this.pellet,
    this.pickDay = pickReturnDay,
    this.relays,
    this.files,
    this.rooms = const {},
    this.sensors = const [],
  });

  final PlanController plan;
  final DateTime Function() clock;
  final PelletController? pellet;
  final ReturnDayPicker pickDay;

  /// Velux et fichiers du service : sans eux, pas de scénario Aération.
  final RelayController? relays;
  final BackgroundFiles? files;

  /// Nom de chaque pièce, par adresse de sa clim, pour choisir celle du réveil en douceur.
  final Map<String, String> rooms;

  /// Capteurs, pour repérer une absence probable et proposer le mode vacances.
  final List<Sensor> sensors;

  Future<void> _leave(BuildContext pContext) async {
    final vDay = await pickDay(pContext);
    if (vDay == null) {
      return;
    }
    await leaveHome(pPlan: plan, pClock: clock, pReturnDay: vDay, pPellet: pellet);
  }

  Future<void> _back() => backHome(plan, clock);

  Future<void> _toggleNight(BuildContext pContext) async {
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vTexts = AppLocalizations.of(pContext);
    final vStarting = !isNightOn(plan.boosts, clock());
    if (vStarting) {
      await plan.startNight(clock());
    } else {
      await plan.stopNight(clock());
    }
    await plan.tick(clock());
    final vRelays = relays;
    if (!vStarting || vRelays == null) {
      return;
    }
    final vToCheck = toCheckBeforeNight(openingStatuses(vRelays.buttons, vRelays.estimateOf));
    if (vToCheck.isEmpty) {
      return;
    }
    final vList = vToCheck
        .map(
          (pStatus) => pStatus.state == OpeningState.open
              ? vTexts.nightCheckOpen(pStatus.name)
              : vTexts.nightCheckUnsure(pStatus.name),
        )
        .join(', ');
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(SnackBar(content: Text(vTexts.nightCheckTitle(vList))));
  }

  bool _wakeOn() =>
      plan.boosts.any((pBoost) => pBoost.kind == BoostKind.wake && pBoost.isLiveAt(clock()));

  Future<void> _toggleWake(BuildContext pContext) async {
    if (_wakeOn()) {
      await plan.cancelWake(clock());
      return;
    }
    final vHosts = await showWakeDialog(pContext, rooms);
    if (vHosts == null) {
      return;
    }
    final vNow = clock();
    // Chaque pièce se réveille à son prochain début de confort, selon le jour : semaine, férié ou
    // télétravail ; sans plage de confort, à la fin de la nuit
    Boost wakeOf(String pHost) {
      final vRoom = plan.rooms.where((pRoom) => pRoom.acHost == pHost).firstOrNull;
      final vWake =
          (vRoom == null ? null : nextComfortStart(vRoom, vNow, plan.calendar)) ?? nightEnd(vNow);

      return wakeBoost(pHost, vWake, vRoom?.targets.comfort ?? const RoomTargets().comfort);
    }

    await plan.scheduleWakes([for (final vHost in vHosts) wakeOf(vHost)], vNow);
    await plan.tick(vNow);
  }

  Future<void> _toggleRemoteTomorrow() async {
    await plan.setCalendar(toggleRemoteDay(plan.calendar, tomorrowOf(clock())));
    await plan.tick(clock());
  }

  Future<void> _toggleGuests(BuildContext pContext) async {
    final vNow = clock();
    if (isGuestsOn(plan.boosts, vNow)) {
      for (final vEntry in activeBoosts(plan.boosts, vNow).entries) {
        if (vEntry.value.kind == BoostKind.guest) {
          await plan.stopBoost(vEntry.key);
        }
      }
      await plan.tick(vNow);
      return;
    }
    final vTexts = AppLocalizations.of(pContext);
    final vHosts = await showWakeDialog(
      pContext,
      rooms,
      pTitle: vTexts.planScenarioGuestsTitle,
      pHint: vTexts.planScenarioGuestsDialogHint,
    );
    if (vHosts == null) {
      return;
    }
    for (final vHost in vHosts) {
      final vComfort = plan.roomOf(vHost)?.targets.comfort ?? const RoomTargets().comfort;
      await plan.startBoost(
        vHost,
        BoostKind.guest,
        max(vComfort, defaultBoost(BoostKind.guest).temp),
        guestsMinutes(vNow),
        vNow,
      );
    }
    await plan.tick(vNow);
  }

  Future<void> _toggleRemote() async {
    await plan.setCalendar(toggleRemoteToday(plan.calendar, clock()));
    await plan.tick(clock());
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vAway = plan.vacation?.isActiveAt(clock()) ?? false;
    final vRemote = isRemoteToday(plan.calendar, clock());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vTexts.planScenariosTitle, style: Theme.of(pContext).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (vAway)
              FilledButton.tonal(
                key: const Key('scenario-back'),
                onPressed: _back,
                child: Text(vTexts.planScenarioBack),
              )
            else
              FilledButton.tonal(
                key: const Key('scenario-leave'),
                onPressed: () => _leave(pContext),
                child: Text(vTexts.planScenarioLeave),
              ),
            if (relays != null && files != null)
              AiringChip(relays: relays!, files: files!, clock: clock),
            FilterChip(
              key: const Key('scenario-night'),
              label: Text(vTexts.planScenarioNight),
              selected: isNightOn(plan.boosts, clock()),
              onSelected: (_) => _toggleNight(pContext),
            ),
            if (rooms.isNotEmpty)
              FilterChip(
                key: const Key('scenario-wake'),
                label: Text(vTexts.planScenarioWake),
                selected: _wakeOn(),
                onSelected: (_) => _toggleWake(pContext),
              ),
            FilterChip(
              key: const Key('scenario-remote'),
              label: Text(vTexts.planScenarioRemote),
              selected: vRemote,
              onSelected: (_) => _toggleRemote(),
            ),
            FilterChip(
              key: const Key('scenario-remote-tomorrow'),
              label: Text(vTexts.planScenarioRemoteTomorrow),
              selected: isRemoteOn(plan.calendar, tomorrowOf(clock())),
              onSelected: (_) => _toggleRemoteTomorrow(),
            ),
            if (rooms.isNotEmpty)
              FilterChip(
                key: const Key('scenario-guests'),
                label: Text(vTexts.planScenarioGuests),
                selected: isGuestsOn(plan.boosts, clock()),
                onSelected: (_) => _toggleGuests(pContext),
              ),
          ],
        ),
        if (!vAway && absenceLikely(sensors, plan.outdoor, clock()))
          Card(
            key: const Key('absence-suggestion'),
            child: ListTile(
              title: Text(vTexts.planAbsenceTitle(absenceDays)),
              subtitle: Text(vTexts.planAbsenceHint),
              trailing: FilledButton.tonal(
                onPressed: () => _leave(pContext),
                child: Text(vTexts.planScenarioLeave),
              ),
            ),
          ),
        const SizedBox(height: 4),
        Text(
          vAway ? vTexts.planScenarioBackHint : vTexts.planScenarioLeaveHint,
          style: Theme.of(pContext).textTheme.bodySmall,
        ),
      ],
    );
  }
}
