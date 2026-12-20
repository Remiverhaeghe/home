import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../background/notify/alert_notifier.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/ac_units.dart';
import '../logic/onecta.dart';
import '../logic/onecta_plan.dart';
import '../state/ac_controller.dart';
import '../state/house_controller.dart';
import '../state/onecta_controller.dart';
import '../state/pellet_controller.dart';
import '../state/plan_controller.dart';
import '../state/relay_controller.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';
import '../storage/clim_timer_store.dart';
import 'ac_screen.dart';
import 'icon_badge.dart';
import 'pellet_screen.dart';
import 'plan_screen.dart';

/// Entrées vers les climatisations, le poêle et le pilotage, en tête de l'onglet Appareils, au-dessus
/// des capteurs. Une entrée sans son contrôleur n'est pas montrée.
class HeatingEntries extends StatelessWidget {
  const HeatingEntries({
    super.key,
    required this.sensors,
    required this.saveFile,
    this.ac,
    this.pellet,
    this.onecta,
    this.plan,
    this.relays,
    this.house,
    this.notifier,
    this.files,
    this.climTimers,
  });

  final SensorsController sensors;

  /// Programmations horaires des clims, pour l'écran du plan.
  final ClimTimerStore? climTimers;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;
  final AcController? ac;
  final PelletController? pellet;
  final OnectaController? onecta;
  final PlanController? plan;
  final RelayController? relays;
  final HouseController? house;
  final AlertNotifier? notifier;
  final BackgroundFiles? files;

  void _open(BuildContext pContext, WidgetBuilder pBuilder) =>
      Navigator.of(pContext).push(MaterialPageRoute<void>(builder: pBuilder));

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    // Chaque entrée est une carte à pastille d'icône colorée
    Widget card(Widget pTile) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Card(clipBehavior: Clip.antiAlias, child: pTile),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(vTexts.heatingTitle, style: Theme.of(pContext).textTheme.titleSmall),
        ),
        ...[
          if (ac != null)
            card(
              ListTile(
                key: const Key('heating-ac'),
                leading: const IconBadge(icon: Icons.ac_unit, color: DeviceTones.ac),
                title: Text(vTexts.acOpen),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(
                  pContext,
                  (_) => AcScreen(
                    controller: ac!,
                    sensors: sensors,
                    onecta: onecta,
                    house: house,
                    plan: plan,
                  ),
                ),
              ),
            ),
          if (pellet != null)
            card(
              ListTile(
                key: const Key('heating-pellet'),
                leading: const IconBadge(
                  icon: Icons.local_fire_department,
                  color: DeviceTones.stove,
                ),
                title: Text(vTexts.pelletOpen),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(pContext, (_) => PelletScreen(controller: pellet!)),
              ),
            ),
          if (ac != null && plan != null)
            card(
              ListTile(
                key: const Key('heating-plan'),
                leading: const IconBadge(icon: Icons.tune, color: DeviceTones.plan),
                title: Text(vTexts.planOpen),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(
                  pContext,
                  (_) => PlanScreen(
                    plan: plan!,
                    ac: ac!,
                    sensors: sensors,
                    pellet: pellet,
                    files: files,
                    climTimers: climTimers,
                    onecta: onecta,
                    relays: relays,
                    house: house,
                    notifier: notifier,
                    saveFile: saveFile,
                    cloudUnits: [
                      for (final vClim in onecta?.clims ?? const <OnectaClim>[])
                        AcUnit(name: vClim.name, host: onectaHostOf(vClim)),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
