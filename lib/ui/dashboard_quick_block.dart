import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/floor_scenes.dart';
import '../logic/plan_scenes.dart';
import '../state/house_plan_controller.dart';
import '../state/pellet_controller.dart';
import '../state/plan_controller.dart';
import '../state/quick_actions.dart';
import 'all_on_dialog.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';
import 'plan_pause_sheet.dart';
import 'plan_scenarios_section.dart' show ReturnDayPicker, pickReturnDay;

/// Une scène d'une pièce, avec le nom de la pièce, pour la lancer depuis l'accueil.
typedef RoomScene = (String room, PlanScene scene);

/// Actions rapides de l'accueil : départ ou retour, tout éteindre, scènes des pièces. Chaque bouton
/// n'est montré que si de quoi l'exécuter est branché.
class DashboardQuickBlock extends StatelessWidget {
  const DashboardQuickBlock({
    super.key,
    required this.clock,
    this.plan,
    this.pellet,
    this.housePlan,
    this.onAllOff,
    this.allOn,
    this.onScene,
    this.pickDay = pickReturnDay,
  });

  final DateTime Function() clock;
  final PlanController? plan;
  final PelletController? pellet;
  final HousePlanController? housePlan;

  /// Éteint les clims et le poêle en marche ; renvoie le nombre de commandes échouées.
  final Future<int> Function()? onAllOff;

  /// « Tout mettre en marche » : les clims en chauffage à une consigne choisie ; rien sans clim.
  final AllOnAction? allOn;

  /// Joue la scène d'une pièce ; renvoie le nombre de commandes échouées.
  final Future<int> Function(String pRoom, PlanScene pScene)? onScene;
  final ReturnDayPicker pickDay;

  Future<void> _leave(BuildContext pContext) async {
    final vDay = await pickDay(pContext);
    if (vDay == null) {
      return;
    }
    await leaveHome(pPlan: plan!, pClock: clock, pReturnDay: vDay, pPellet: pellet);
  }

  Future<void> _allOn(BuildContext pContext, AllOnAction pAction) async {
    final vValue = await showDialog<double>(
      context: pContext,
      builder: (_) => AllOnDialog(initial: pAction.target()),
    );
    if (vValue == null || !pContext.mounted) {
      return;
    }
    await pAction.saveTarget?.call(vValue);
    if (pContext.mounted) {
      await _report(pContext, () => pAction.run(vValue));
    }
  }

  Future<void> _report(BuildContext pContext, Future<int> Function() pCommand) async {
    final vFailed = await pCommand();
    if (vFailed > 0 && pContext.mounted) {
      ScaffoldMessenger.of(pContext)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(pContext).housePlanGroupFailed(vFailed))),
        );
    }
  }

  List<RoomScene> _scenes() => [
    if (onScene != null && housePlan != null)
      for (final vRoom in housePlan!.plan.rooms)
        for (final vScene in vRoom.scenes) (vRoom.name, vScene),
  ];

  /// Scènes jouées dans toutes les pièces d'un étage qui les ont en commun.
  List<FloorScene> _floorScenes() =>
      onScene != null && housePlan != null ? floorScenes(housePlan!.plan) : const [];

  Future<int> _playFloor(FloorScene pScene) async {
    var rFailed = 0;
    for (final (vRoom, vScene) in pScene.rooms) {
      rFailed += await onScene!(vRoom, vScene);
    }

    return rFailed;
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return ListenableBuilder(
      listenable: Listenable.merge([?plan, ?housePlan]),
      builder: (pContext, _) {
        final vScenes = _scenes();
        final vFloors = _floorScenes();
        if (plan == null && onAllOff == null && allOn == null && vScenes.isEmpty) {
          return const SizedBox.shrink();
        }
        final vAway = plan?.vacation?.isActiveAt(clock()) ?? false;
        final vPaused = plan?.isPaused(clock()) ?? false;

        return Column(
          key: const Key('dash-quick'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.bolt_outlined, text: vTexts.dashQuickTitle),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (plan != null && vAway)
                  FilledButton.tonalIcon(
                    key: const Key('dash-quick-back'),
                    icon: const Icon(Icons.home_outlined),
                    label: Text(vTexts.dashQuickBack),
                    onPressed: () => backHome(plan!, clock),
                  ),
                if (plan != null && !vAway)
                  FilledButton.tonalIcon(
                    key: const Key('dash-quick-leave'),
                    icon: const Icon(Icons.directions_walk),
                    label: Text(vTexts.dashQuickLeave),
                    onPressed: () => _leave(pContext),
                  ),
                if (plan != null)
                  FilledButton.tonalIcon(
                    key: const Key('dash-quick-pause'),
                    icon: Icon(vPaused ? Icons.play_arrow_outlined : Icons.pause_outlined),
                    label: Text(
                      vPaused
                          ? vTexts.planPauseResume(
                              MaterialLocalizations.of(pContext).formatTimeOfDay(
                                TimeOfDay.fromDateTime(plan!.pausedUntil!),
                                alwaysUse24HourFormat: true,
                              ),
                            )
                          : vTexts.planPauseButton,
                    ),
                    onPressed: () => togglePlanPause(pContext, plan!, clock()),
                  ),
                if (allOn case final vAllOn?)
                  FilledButton.tonalIcon(
                    key: const Key('dash-quick-on'),
                    icon: const Icon(Icons.power_settings_new),
                    label: Text(
                      vTexts.dashQuickAllOnAt(UnitsScope.of(pContext).temp(vAllOn.target())),
                    ),
                    onPressed: () => _allOn(pContext, vAllOn),
                  ),
                if (onAllOff != null)
                  FilledButton.tonalIcon(
                    key: const Key('dash-quick-off'),
                    icon: const Icon(Icons.power_off_outlined),
                    label: Text(vTexts.housePlanAllOff),
                    onPressed: () => _report(pContext, onAllOff!),
                  ),
                for (final vFloor in vFloors)
                  ActionChip(
                    key: Key('dash-quick-floor-${vFloor.floor}-${vFloor.name}'),
                    avatar: const Icon(Icons.layers_outlined),
                    label: Text(vTexts.dashQuickFloorScene(vFloor.floor, vFloor.name)),
                    onPressed: () => _report(pContext, () => _playFloor(vFloor)),
                  ),
                for (final (vRoom, vScene) in vScenes)
                  ActionChip(
                    key: Key('dash-quick-scene-$vRoom-${vScene.name}'),
                    avatar: Icon(vScene.on ? Icons.power_settings_new : Icons.power_off_outlined),
                    label: Text('$vRoom · ${vScene.name}'),
                    onPressed: () => _report(pContext, () => onScene!(vRoom, vScene)),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Ce qu'il faut à « Tout mettre en marche » : la commande, la consigne gardée et son réglage.
class AllOnAction {
  const AllOnAction({required this.run, required this.target, this.saveTarget});

  /// Allume les clims en chauffage à la consigne ; renvoie le nombre de clims en échec.
  final Future<int> Function(double pValue) run;

  /// Dernière consigne choisie (21 °C au départ).
  final double Function() target;

  /// Garde la consigne pour la fois suivante.
  final Future<void> Function(double pValue)? saveTarget;
}
