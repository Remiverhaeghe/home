import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/reading.dart';
import '../logic/clim_fallback.dart';
import '../logic/alerts.dart';
import '../logic/room_alerts.dart';
import '../logic/advice.dart';
import '../logic/month_heating.dart';
import '../logic/monthly_report.dart';
import '../logic/pdf_report.dart';
import '../logic/room_day_dial.dart';
import '../logic/rooms.dart';
import '../state/dashboard_prefs_controller.dart';
import '../state/plan_devices.dart';
import '../state/house_controller.dart';
import '../state/ac_controller.dart';
import '../logic/site_budget.dart';
import '../state/drying_controller.dart';
import '../state/site_budget_controller.dart';
import 'dashboard_title.dart';
import 'house_budget_card.dart';
import '../state/pellet_controller.dart';
import '../storage/background_files.dart';
import '../state/notes_controller.dart';
import '../state/sensors_controller.dart';
import '../state/weather_controller.dart';
import '../storage/probe_store.dart';
import 'floor_plan_section.dart';
import '../logic/plan_devices.dart';
import 'house_heat_section.dart';
import '../state/house_plan_controller.dart';
import 'house_screen.dart';
import 'dashboard_extra_blocks.dart' show dashboardAlerts;
import 'room_alerts_view.dart';
import 'room_sheet_screen.dart';
import 'rooms_atelier_section.dart';
import 'rooms_chantier_section.dart';
import 'rooms_analysis_section.dart';
import 'rooms_heatmap.dart';
import 'rooms_day_strip.dart';
import 'rooms_leak_section.dart';
import 'rooms_probes.dart';
import 'rooms_quiet_section.dart';
import 'rooms_week_pdf.dart';
import 'level_style.dart';
import 'room_icons_scope.dart';
import 'rooms_year_pdf.dart';
import 'units_scope.dart';
import 'widget_rooms_screen.dart';

/// Les pièces : mesure du moment, humidité visée, pièce la plus fraîche et la plus humide, et
/// conseils d'aération.
/// Les exports PDF proposés par le menu de la barre.
enum _Export { bilan, week, month, year }

class RoomsScreen extends StatelessWidget {
  const RoomsScreen({
    super.key,
    this.top,
    required this.sensors,
    required this.house,
    this.weather,
    this.saveFile,
    this.probeStore,
    this.probeNames = const {},
    this.notes,
    this.drying,
    this.budget,
    this.pinRoom,
    this.pickFile,
    this.files,
    this.ac,
    this.pellet,
    this.plan,
    this.deviceInfos,
    this.commands,
    this.live,
    this.dashboardPrefs,
    this.clock = DateTime.now,
  });

  /// Entrées rangées en tête de la liste (écrans de la maison venus du menu).
  final Widget? top;
  final SensorsController sensors;
  final HouseController house;
  final WeatherController? weather;

  /// Enregistre le bilan PDF ; sans lui, pas de bouton d'export.
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;
  final DateTime Function() clock;

  /// Journal des sondes du poêle et des clims, et leur nom ; sans eux, pas de section sondes.
  final ProbeStore? probeStore;
  final Map<String, String> probeNames;

  /// Notes de la maison, pour celles de chaque pièce ; sans elles, la fiche n'en montre pas.
  final NotesController? notes;
  final DryingController? drying;
  final SiteBudgetController? budget;
  final Future<bool> Function(String pRoom)? pinRoom;

  /// Choisit un fichier texte ; sans lui, pas d'import des dépenses d'Atelier.
  final Future<String?> Function()? pickFile;

  /// Carnet d'entretien : sert aux rappels de séchage.
  final BackgroundFiles? files;

  /// Clims et poêle : donnent la dépense de chauffage du rapport du mois quand les jours gardés le couvrent.
  final AcController? ac;
  final PelletController? pellet;

  /// Plan de la maison, pour le champ de chaleur en tête de l'onglet ; sans lui, pas de champ.
  final HousePlanController? plan;

  /// État des appareils posés sur le plan, pour les foyers du champ de chaleur.
  final List<PlanDeviceInfo> Function()? deviceInfos;

  /// Commandes des appareils, pour la fiche d'une pièce.
  final PlanCommands? commands;

  /// Ce qui fait changer l'état des appareils.
  final Listenable? live;

  /// Accueil réglable : la fiche d'une pièce y épingle des favoris.
  final DashboardPrefsController? dashboardPrefs;

  /// L'étage seul quand l'humidité est bonne ; la plage visée s'ajoute quand elle ne l'est pas.
  Widget? _tileSubtitle(
    AppLocalizations pTexts,
    RoomStatus pRoom,
    List<SensorAlert> pAlerts, {
    required bool pShowFloor,
  }) {
    final vParts = [
      if (pShowFloor && pRoom.floor != null) floorName(pTexts, pRoom.floor!),
      if (pRoom.state != HumidityState.fine)
        pTexts.roomsRange(pRoom.range.min.round(), pRoom.range.max.round()),
    ];

    if (pAlerts.isEmpty) {
      return vParts.isEmpty ? null : Text(vParts.join(' · '));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (vParts.isNotEmpty) Text(vParts.join(' · ')),
        RoomAlertList(alerts: pAlerts),
      ],
    );
  }

  Future<void> _export(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vNow = clock();
    final vPdf = buildReportPdf(
      buildRoomReports(sensors.sensors, house.house, vNow),
      vNow,
      pUnits: UnitsScope.of(pContext),
    );
    if (await saveFile!('home-bilan.pdf', vPdf)) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.roomsPdfSaved)));
    }
  }

  /// Rapport PDF d'un des douze derniers mois entiers : températures par pièce et notes de la maison.
  Future<void> _exportMonth(BuildContext pContext) async {
    final vUnits = UnitsScope.of(pContext);
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vNow = clock();
    final vFormat = DateFormat.yMMMM(Localizations.localeOf(pContext).toString());
    final vMonth = await showDialog<DateTime>(
      context: pContext,
      builder: (pDialog) => SimpleDialog(
        title: Text(vTexts.roomsMonthChoose),
        children: [
          for (var vBack = 1; vBack <= 12; vBack++)
            SimpleDialogOption(
              key: Key('month-choice-$vBack'),
              onPressed: () => Navigator.pop(pDialog, DateTime(vNow.year, vNow.month - vBack)),
              child: Text(vFormat.format(DateTime(vNow.year, vNow.month - vBack))),
            ),
        ],
      ),
    );
    if (vMonth == null) {
      return;
    }
    final vReport = buildMonthlyReport(
      sensors.sensors,
      house.house,
      vMonth,
      notes?.notes ?? const [],
    );
    final vName = 'home-rapport-${vMonth.year}-${vMonth.month.toString().padLeft(2, '0')}.pdf';
    final vHeating = ac == null
        ? null
        : monthHeating(
            pAc: ac!.runs,
            pHosts: [for (final vUnit in ac!.units) vUnit.host],
            pPellet: pellet?.stove == null ? null : pellet!.runs,
            pMonth: vMonth,
            pNow: vNow,
          );
    if (await saveFile!(
      vName,
      buildMonthlyReportPdf(
        vReport,
        vNow,
        pHeating: vHeating,
        pExpenses: itemsOfMonth(budget?.items ?? const [], vMonth),
        pUnits: vUnits,
      ),
    )) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.roomsMonthPdfSaved)));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vNumber = NumberFormat('0.0', Localizations.localeOf(pContext).toString());
    final vUnits = UnitsScope.of(pContext);

    return Scaffold(
      appBar: AppBar(
        title: Text(vTexts.roomsTitle),
        actions: [
          if (saveFile != null)
            ListenableBuilder(
              listenable: Listenable.merge([sensors, house]),
              builder: (pContext, _) => PopupMenuButton<_Export>(
                key: const Key('rooms-exports'),
                tooltip: vTexts.roomsExportsOpen,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onSelected: (pExport) => switch (pExport) {
                  _Export.bilan => _export(pContext),
                  _Export.week => exportWeekPdf(
                    pContext,
                    pSensors: sensors,
                    pHouse: house,
                    pSaveFile: saveFile!,
                    pNotes: notes,
                    pClock: clock,
                  ),
                  _Export.month => _exportMonth(pContext),
                  _Export.year => exportYearPdf(
                    pContext,
                    pSensors: sensors,
                    pHouse: house,
                    pSaveFile: saveFile!,
                    pNotes: notes,
                    pBudget: budget,
                    pAc: ac,
                    pPellet: pellet,
                    pClock: clock,
                  ),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    key: const Key('rooms-pdf'),
                    value: _Export.bilan,
                    enabled: roomStatuses(
                      sensors.live(house.house, clock()).sensors,
                      house.house,
                    ).isNotEmpty,
                    child: Text(vTexts.roomsPdfOpen),
                  ),
                  PopupMenuItem(
                    key: const Key('rooms-week-pdf'),
                    value: _Export.week,
                    child: Text(vTexts.roomsWeekPdfOpen),
                  ),
                  PopupMenuItem(
                    key: const Key('rooms-month-pdf'),
                    value: _Export.month,
                    child: Text(vTexts.roomsMonthPdfOpen),
                  ),
                  PopupMenuItem(
                    key: const Key('rooms-year-pdf'),
                    value: _Export.year,
                    child: Text(vTexts.roomsYearPdfOpen),
                  ),
                ],
              ),
            ),
          if (files != null)
            IconButton(
              key: const Key('rooms-widget'),
              tooltip: vTexts.widgetRoomsOpen,
              icon: const Icon(Icons.widgets_outlined),
              onPressed: () => Navigator.of(pContext).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      WidgetRoomsScreen(files: files!, sensors: sensors, house: house.house),
                ),
              ),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([sensors, house, ?weather]),
        builder: (pContext, _) {
          final vLive = sensors.live(house.house, clock());
          final vRooms = roomStatuses(vLive.sensors, house.house);
          final vAlerts = alertsByRoom(
            dashboardAlerts(sensors.sensors, house.house, clock()),
            house.house,
          );
          if (vRooms.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(vTexts.roomsEmpty, textAlign: TextAlign.center),
              ),
            );
          }
          final vOutdoor = weather?.readings.isEmpty ?? true ? null : weather!.readings.last;
          final vAdvice = adviceFor(vRooms, vOutdoor);
          // L'étage ne s'écrit que s'il distingue les pièces : pas la même ligne partout
          final vShowFloor = {for (final vRoom in vRooms) vRoom.floor}.length > 1;
          final vHumidest = vRooms.length > 1
              ? vRooms.reduce((pA, pB) => pB.humidity > pA.humidity ? pB : pA)
              : null;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ?top,
              if (vAdvice.isNotEmpty) ...[
                DashboardTitle(icon: Icons.lightbulb_outline, text: vTexts.adviceTitle),
                for (final vItem in vAdvice)
                  Card(
                    child: ListTile(
                      leading: Icon(switch (vItem.kind) {
                        AdviceKind.ventilate => Icons.air,
                        AdviceKind.keepClosed => Icons.sensor_window_outlined,
                        AdviceKind.dryAir => Icons.water_drop_outlined,
                      }),
                      title: Text(switch (vItem.kind) {
                        AdviceKind.ventilate => vTexts.adviceVentilate(vItem.room),
                        AdviceKind.keepClosed => vTexts.adviceKeepClosed(vItem.room),
                        AdviceKind.dryAir => vTexts.adviceDryAir(vItem.room),
                      }),
                    ),
                  ),
                const SizedBox(height: 16),
              ],
              if (plan != null)
                HouseHeatSection(
                  plan: plan!,
                  sensors: sensors.sensors,
                  house: house.house,
                  infos: deviceInfos,
                  clock: clock,
                ),
              RoomsHeatMap(rooms: vRooms),
              FloorPlanSection(sensors: sensors.sensors, house: house.house),
              if (probeStore != null)
                RoomsProbes(
                  store: probeStore!,
                  names: probeNames,
                  sensors: sensors,
                  house: house,
                  clock: clock,
                  saveFile: saveFile,
                ),
              if (budget != null) HouseBudgetCard(controller: budget!),
              RoomsLeakSection(sensors: sensors.sensors, house: house.house),
              RoomsDayStrip(
                days: roomsDay(roomStatuses(vLive.sensors, house.house), vLive.sensors, clock()),
              ),
              for (final (vIndex, vRoom) in vRooms.indexed)
                Card(
                  child: ListTile(
                    key: Key('room-${vRoom.room}'),
                    onLongPress: () => showRoomIconPicker(pContext, vRoom.room),
                    onTap: () => Navigator.of(pContext).push(
                      MaterialPageRoute<void>(
                        builder: (_) => RoomSheetScreen(
                          room: vRoom.room,
                          sensors: sensors,
                          house: house,
                          notes: notes,
                          drying: drying,
                          budget: budget,
                          pinRoom: pinRoom,
                          files: files,
                          saveFile: saveFile,
                          plan: plan,
                          deviceInfos: deviceInfos,
                          commands: commands,
                          live: live,
                          favorites: dashboardPrefs,
                          offPeak: ac?.runs.offPeak,
                          clock: clock,
                        ),
                      ),
                    ),
                    leading: _HumidityDot(state: vRoom.state),
                    title: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        RoomIcon(vRoom.room),
                        Text(vRoom.room),
                        if (vRooms.length > 1 && vIndex == 0)
                          _Badge(
                            key: Key('coldest-${vRoom.room}'),
                            icon: Icons.ac_unit,
                            label: vTexts.roomsColdest,
                          ),
                        if (!vLive.rooms.contains(vRoom.room.toLowerCase()) &&
                            _isFrozenRoom(vRoom, vLive.sensors, clock()))
                          _Badge(
                            key: Key('frozen-${vRoom.room}'),
                            icon: Icons.pause_circle_outline,
                            label: vTexts.sensorFrozen,
                          ),
                        if (vLive.rooms.contains(vRoom.room.toLowerCase()))
                          _Badge(
                            key: Key('via-clim-${vRoom.room}'),
                            icon: Icons.air,
                            label: vTexts.roomsViaClim,
                          ),
                        if (vRoom == vHumidest)
                          _Badge(
                            key: Key('humidest-${vRoom.room}'),
                            icon: Icons.water_drop_outlined,
                            label: vTexts.roomsHumidest,
                          ),
                      ],
                    ),
                    dense: true,
                    subtitle: _tileSubtitle(
                      vTexts,
                      vRoom,
                      vAlerts[vRoom.room] ?? const [],
                      pShowFloor: vShowFloor,
                    ),
                    trailing: Text(
                      vTexts.roomsReading(vUnits.temp(vRoom.temp), vNumber.format(vRoom.humidity)),
                      style: TextStyle(
                        color: vRoom.state == HumidityState.fine
                            ? null
                            : Theme.of(pContext).colorScheme.error,
                      ),
                    ),
                  ),
                ),
              RoomsQuietSection(sensors: sensors.sensors, house: house.house, now: clock()),
              if (saveFile != null)
                ExpansionTile(
                  key: const Key('rooms-exchange'),
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    vTexts.roomsExchangeTitle,
                    style: Theme.of(pContext).textTheme.titleMedium,
                  ),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RoomsAtelierSection(house: house.house, saveFile: saveFile!),
                    if (budget != null && pickFile != null)
                      RoomsChantierSection(
                        budget: budget!,
                        saveFile: saveFile!,
                        pickFile: pickFile!,
                        clock: clock,
                        ac: ac,
                      ),
                  ],
                ),
              RoomsAnalysisSection(
                sensors: sensors.sensors,
                house: house.house,
                now: clock(),
                outdoor: weather?.readings ?? const [],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Pastille d'état de l'humidité d'une pièce : verte si elle est bonne, ambre trop sèche, bleue trop
/// humide. La couleur ne porte pas seule le sens : l'icône change aussi.
class _HumidityDot extends StatelessWidget {
  const _HumidityDot({required this.state});

  final HumidityState state;

  @override
  Widget build(BuildContext pContext) {
    final (icon, color) = switch (state) {
      HumidityState.fine => (
        levelStyle(pContext, StateLevel.ok).icon,
        levelStyle(pContext, StateLevel.ok).color,
      ),
      HumidityState.dry => (Icons.wb_sunny_outlined, Colors.amber),
      HumidityState.humid => (Icons.water_drop, Colors.blue),
    };

    return Icon(icon, color: color);
  }
}

/// Petite icône à côté du nom, avec son texte en infobulle et pour le lecteur d'écran.
/// Vrai quand tous les capteurs de la pièce sont figés sur un relevé ancien.
bool _isFrozenRoom(RoomStatus pRoom, List<Sensor> pSensors, DateTime pNow) {
  final vSensors = [
    for (final vSensor in pSensors)
      if (pRoom.sensors.contains(vSensor.name)) vSensor,
  ];

  return vSensors.isNotEmpty && vSensors.every((pSensor) => isFrozen(pSensor, pNow));
}

class _Badge extends StatelessWidget {
  const _Badge({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext pContext) => Padding(
    padding: const EdgeInsets.only(left: 6),
    child: Tooltip(
      message: label,
      child: Icon(icon, size: 16, semanticLabel: label),
    ),
  );
}
