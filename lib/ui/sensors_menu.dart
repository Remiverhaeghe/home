/// Menu « Plus » de l'écran des capteurs : les écrans par familles, la page du menu, les tuiles des
/// onglets et le plan de la maison. Séparé de [SensorsScreen] pour garder chaque fichier court.
library;

import 'package:flutter/material.dart';
import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/house.dart';
import '../state/plan_devices.dart';
import 'about_screen.dart';
import 'menu_screens.dart';
import 'calendar_screen.dart';
import 'ac_screen.dart';
import 'overlay_screen.dart';
import 'plan_screen.dart';
import 'appearance_screen.dart';
import 'backup_screen.dart';
import 'compare_screen.dart';
import 'forecast_screen.dart';
import 'site_journal_screen.dart';
import 'menu_entry.dart';
import 'menu_hub_screen.dart';
import 'tabbed_screen.dart';
import 'tour_screen.dart';
import 'house_plan_screen.dart';
import 'place_assistant_screen.dart';
import 'place_list_screen.dart';
import '../logic/place_sorting.dart';
import 'house_screen.dart';
import 'pellet_screen.dart';
import 'plan_badges_for.dart';
import 'relay_screen.dart';
import 'reminders_screen.dart';
import 'self_test_checks.dart';
import 'self_test_screen.dart';
import 'wall_display.dart';
import 'wall_screen.dart';
import 'sensors_screen.dart';

extension SensorsMenu on SensorsScreen {
  /// Les écrans du menu « Plus », par familles ; la recherche les reprend.
  List<MenuGroup> menuGroups(BuildContext pContext, AppLocalizations pTexts) {
    final vGroups = <MenuGroup>[
      MenuGroup(pTexts.menuGroupHouse, [
        if (houseController != null)
          MenuEntry(
            Icons.meeting_room_outlined,
            pTexts.roomsOpen,
            () => open(pContext, (_) => roomsMenuScreen(this)),
          ),
        if (houseController != null)
          MenuEntry(
            Icons.home_work_outlined,
            pTexts.houseOpen,
            () => open(
              pContext,
              (_) => HouseScreen(controller: houseController!, weather: weatherController),
            ),
          ),
        if (placeList != null)
          MenuEntry(
            Icons.label_outline,
            pTexts.placeListOpen,
            () => open(
              pContext,
              (_) =>
                  PlaceListScreen(controller: placeList!, house: houseController, plan: housePlan),
            ),
          ),
        if (houseController != null &&
            placeList != null &&
            sensorsToSort(
              controller.sensors.map((pSensor) => pSensor.name),
              houseController!.house,
            ).isNotEmpty)
          MenuEntry(
            Icons.checklist_outlined,
            pTexts.placeAssistantOpen,
            () => open(
              pContext,
              (_) => PlaceAssistantScreen(
                sensors: controller,
                house: houseController!,
                places: placeList!,
              ),
            ),
          ),
        if (housePlan != null)
          MenuEntry(Icons.map_outlined, pTexts.housePlanOpen, () => openHousePlan(pContext)),
        if (planController != null)
          MenuEntry(
            Icons.calendar_month_outlined,
            pTexts.calendarOpen,
            () => open(pContext, (_) => CalendarScreen(plan: planController!)),
          ),
        if (notes != null)
          MenuEntry(
            Icons.construction_outlined,
            pTexts.siteJournalOpen,
            () => open(
              pContext,
              (_) => SiteJournalScreen(notes: notes!, drying: drying, saveFile: saveFile),
            ),
          ),
        if (controller.sensors.isNotEmpty)
          MenuEntry(
            Icons.build_outlined,
            pTexts.careOpen,
            () => open(
              pContext,
              (_) => careMenuScreen(
                texts: pTexts,
                sensors: controller,
                saveFile: saveFile,
                house: houseController,
                weather: weatherController,
                files: files,
                background: background,
                link: link,
                detail: detailLog,
              ),
            ),
          ),
      ]),
      MenuGroup(pTexts.menuGroupHeating, [
        if (acController != null && planController != null)
          MenuEntry(
            Icons.tune,
            pTexts.planOpen,
            () => open(
              pContext,
              (_) => PlanScreen(
                plan: planController!,
                ac: acController!,
                sensors: controller,
                pellet: pelletController,
                files: files,
                relays: relayController,
                house: houseController,
                notifier: notifier,
                saveFile: saveFile,
              ),
            ),
          ),
        if (acController != null)
          MenuEntry(
            Icons.ac_unit,
            pTexts.acOpen,
            () => open(
              pContext,
              (_) => AcScreen(
                controller: acController!,
                sensors: controller,
                onecta: onectaController,
                house: houseController,
                plan: planController,
              ),
            ),
          ),
        if (pelletController != null)
          MenuEntry(
            Icons.local_fire_department_outlined,
            pTexts.pelletOpen,
            () => open(pContext, (_) => PelletScreen(controller: pelletController!)),
          ),
        if (relayController != null)
          MenuEntry(
            Icons.garage_outlined,
            pTexts.garageVeluxOpen,
            () => open(
              pContext,
              (_) => TabbedScreen(
                title: pTexts.garageVeluxOpen,
                tabs: [
                  (
                    pTexts.garageTitle,
                    RelayScreen.garage(controller: relayController!, embedded: true),
                  ),
                  (
                    pTexts.veluxTitle,
                    RelayScreen.velux(controller: relayController!, embedded: true),
                  ),
                ],
              ),
            ),
          ),
      ]),
      MenuGroup(pTexts.menuGroupAnalysis, [
        if (weatherController != null)
          MenuEntry(
            Icons.wb_twilight_outlined,
            pTexts.forecastOpen,
            () => open(
              pContext,
              (_) => ForecastScreen(
                weather: weatherController!,
                sensors: controller.sensors,
                ac: acController,
                pellet: pelletController,
              ),
            ),
          ),
        if (controller.sensors.length > 1)
          MenuEntry(
            Icons.compare_arrows,
            pTexts.compareOpen,
            () => open(pContext, (_) => CompareScreen(controller: controller)),
          ),
        if (controller.sensors.length > 2)
          MenuEntry(
            Icons.stacked_line_chart,
            pTexts.overlayOpen,
            () => open(pContext, (_) => OverlayScreen(controller: controller)),
          ),
        if (files != null)
          MenuEntry(
            Icons.timeline,
            pTexts.timelineOpen,
            () => open(
              pContext,
              (_) => timelineMenuScreen(
                files: files!,
                detail: detailLog,
                notes: notes,
                drying: drying,
                ac: acController,
                pellet: pelletController,
              ),
            ),
          ),
      ]),
      MenuGroup(pTexts.menuGroupData, [
        MenuEntry(
          Icons.ios_share,
          pTexts.exportFile,
          () => exportForAtelier(pContext, this),
          enabled: controller.sensors.isNotEmpty,
        ),
        MenuEntry(Icons.history, pTexts.csvOpen, () => importCsv(pContext)),
        if (backupFiles != null && onRestored != null)
          MenuEntry(
            Icons.backup_outlined,
            pTexts.backupOpen,
            () => open(
              pContext,
              (_) => BackupScreen(
                files: backupFiles!,
                pickFile: pickFile,
                saveFile: saveFile,
                onRestored: onRestored!,
                background: files,
              ),
            ),
          ),
      ]),
      MenuGroup(pTexts.menuGroupTools, [
        if (acController != null)
          MenuEntry(
            Icons.tablet_android,
            pTexts.wallOpen,
            () => open(
              pContext,
              (_) => WallScreen(
                sensors: controller,
                ac: acController!,
                display: wallDisplay ?? PlatformWallDisplay(),
                live: Listenable.merge([?onectaController, ?pelletController]),
                plan: housePlan,
                house: houseController?.house ?? const House(),
                running: () => planDeviceInfos(
                  sensors: controller.sensors,
                  ac: acController,
                  onecta: onectaController,
                  pellet: pelletController,
                  house: houseController?.house ?? const House(),
                ),
              ),
            ),
          ),
        if (appearance != null)
          MenuEntry(
            Icons.palette_outlined,
            pTexts.appearanceOpen,
            () => open(pContext, (_) => AppearanceScreen(controller: appearance!)),
          ),
        if (files != null)
          MenuEntry(
            Icons.checklist,
            pTexts.remindersOpen,
            () => open(pContext, (_) => RemindersScreen(files: files!)),
          ),
        MenuEntry(
          Icons.tour_outlined,
          pTexts.tourOpen,
          () => open(pContext, (_) => const TourScreen()),
        ),
        if (files != null)
          MenuEntry(
            Icons.fact_check_outlined,
            pTexts.selfTestOpen,
            () => open(
              pContext,
              (_) => SelfTestScreen(
                detail: detailLog,
                checks: buildSelfTestChecks(
                  pTexts,
                  background: background,
                  files: files,
                  link: link ?? BleTp357Link(),
                  ac: acController,
                  pellet: pelletController,
                  relays: relayController,
                ),
              ),
            ),
          ),
        if (errorLog != null)
          MenuEntry(
            Icons.receipt_long_outlined,
            pTexts.logsOpen,
            () => open(pContext, (_) => logsMenuScreen(this)),
          ),
        if (errorLog != null)
          MenuEntry(
            Icons.info_outline,
            pTexts.aboutOpen,
            () => open(
              pContext,
              (_) => AboutScreen(
                log: errorLog!,
                saveFile: saveFile,
                detail: detailLog,
                files: files,
                probes: probeStore,
                settingsJournal: settingsJournal,
                access: access,
                logs: (_) => logsMenuScreen(this),
              ),
            ),
          ),
      ]),
    ].where((pGroup) => pGroup.entries.isNotEmpty).toList();

    return vGroups;
  }

  /// Page du menu : écrans et actions par famille, recherche, accès aux [settings] (sans eux, pas
  /// de tuile). Avec [popOnTap], le menu se ferme au choix d'une tuile.
  Widget menuHub(
    BuildContext pContext, {
    Widget? settings,
    bool popOnTap = false,
    bool essentials = false,
  }) {
    final vTexts = AppLocalizations.of(pContext);
    MenuGroup close(MenuGroup pGroup) => !popOnTap
        ? pGroup
        : MenuGroup(pGroup.title, [
            for (final vEntry in pGroup.entries)
              MenuEntry(vEntry.icon, vEntry.label, () {
                Navigator.of(pContext).pop();
                vEntry.onTap();
              }, enabled: vEntry.enabled),
          ]);

    return MenuHubScreen(
      groups: [
        if (settings != null)
          MenuGroup(vTexts.menuGroupSettings, [
            MenuEntry(Icons.settings, vTexts.navSettings, () => open(pContext, (_) => settings)),
          ]),
        for (final vGroup in _menuFor(vTexts, menuGroups(pContext, vTexts), essentials))
          close(vGroup),
      ],
    );
  }

  /// Avec les onglets, le menu garde ce qu'on règle rarement : la maison (emplacements, calendrier,
  /// chantier, entretien), les analyses, les données et l'appli. Ce qu'on utilise tous les jours
  /// reste dans son onglet : les pièces et le plan dans Maison, les clims, le poêle et les relais
  /// dans Appareils ([menuTiles]).
  List<MenuGroup> _menuFor(AppLocalizations pTexts, List<MenuGroup> pGroups, bool pEssentials) {
    if (!(pEssentials || devicesTop != null)) {
      return pGroups;
    }
    final vInTabs = {pTexts.roomsOpen, pTexts.housePlanOpen};

    return [
      for (final vGroup in pGroups)
        if (vGroup.title != pTexts.menuGroupHeating)
          MenuGroup(vGroup.title, [
            for (final vEntry in vGroup.entries)
              if (!vInTabs.contains(vEntry.label)) vEntry,
          ]),
    ].where((pGroup) => pGroup.entries.isNotEmpty).toList();
  }

  /// Entrée en tête de l'onglet Maison : le plan de la maison. Les autres écrans de la maison sont
  /// au menu.
  Widget menuTiles(BuildContext pContext, {required bool house}) {
    final vTexts = AppLocalizations.of(pContext);
    final vEntries = [
      if (house)
        for (final vGroup in menuGroups(pContext, vTexts))
          if (vGroup.title == vTexts.menuGroupHouse)
            ...vGroup.entries.where((pEntry) => pEntry.label == vTexts.housePlanOpen),
    ];

    return Column(
      children: [
        for (final vEntry in vEntries)
          ListTile(
            key: Key('menu-tile-${vEntry.label}'),
            leading: Icon(vEntry.icon),
            title: Text(vEntry.label),
            trailing: const Icon(Icons.chevron_right),
            enabled: vEntry.enabled,
            onTap: vEntry.onTap,
          ),
      ],
    );
  }

  /// Ouvre le plan complet de la maison, avec l'état et les commandes des appareils posés.
  void openHousePlan(BuildContext pContext) {
    open(
      pContext,
      (_) => HousePlanScreen(
        controller: housePlan!,
        house: houseController?.house ?? const House(),
        saveFile: saveFile,
        badges: () => planBadgesFor(
          pSensors: controller.sensors,
          pHouse: houseController?.house ?? const House(),
          pPlan: housePlan?.plan,
          pNow: DateTime.now(),
          pRelays: relayController,
          pConditions: weatherController?.conditions,
        ),
        link: PlanDevicesLink(
          live: Listenable.merge([
            controller,
            ?acController,
            ?onectaController,
            ?pelletController,
            ?relayController,
          ]),
          infos: () => planDeviceInfos(
            sensors: controller.sensors,
            ac: acController,
            onecta: onectaController,
            pellet: pelletController,
            relays: relayController,
            house: houseController?.house ?? const House(),
          ),
          commands: PlanCommands(
            ac: acController,
            onecta: onectaController,
            pellet: pelletController,
            relays: relayController,
          ),
        ),
      ),
    );
  }
}
