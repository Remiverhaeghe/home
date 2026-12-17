import '../logic/readings_csv.dart';
import 'action_label.dart';
import 'csv_export_button.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/heating_costs.dart';
import '../logic/climate_stats.dart';
import '../logic/house_plan.dart';
import '../logic/notes.dart';
import '../logic/pdf_report.dart';
import '../logic/plan_devices.dart';
import '../logic/reading.dart';
import '../logic/room_alerts.dart';
import '../logic/room_day_dial.dart';
import '../logic/room_devices.dart';
import '../logic/room_sheet.dart';
import '../logic/site_budget.dart';
import '../logic/dashboard_prefs.dart';
import '../state/dashboard_prefs_controller.dart';
import '../state/drying_controller.dart';
import '../state/site_budget_controller.dart';
import '../storage/background_files.dart';
import '../state/house_controller.dart';
import '../state/house_plan_controller.dart';
import '../state/notes_controller.dart';
import '../state/plan_devices.dart';
import '../state/sensors_controller.dart';
import 'dashboard_title.dart';
import 'drying_section.dart';
import 'dashboard_extra_blocks.dart' show dashboardAlerts;
import 'room_alerts_view.dart';
import 'room_cooling_section.dart';
import 'room_devices_section.dart';
import 'season_compare_section.dart';
import 'room_courses_section.dart';
import 'site_budget_section.dart';
import 'house_screen.dart' show floorName;
import 'room_note_dialog.dart';
import 'room_day_dial.dart';
import 'room_icons_scope.dart';
import 'room_views.dart';
import 'units_scope.dart';
import 'chart_legend.dart';

/// Fiche d'une pièce : mesure du moment, extrêmes de la semaine, dimensions, capteurs et notes.
class RoomSheetScreen extends StatelessWidget {
  const RoomSheetScreen({
    super.key,
    required this.room,
    required this.sensors,
    required this.house,
    this.notes,
    this.drying,
    this.budget,
    this.pinRoom,
    this.files,
    this.saveFile,
    this.plan,
    this.deviceInfos,
    this.commands,
    this.live,
    this.favorites,
    this.offPeak,
    this.clock = DateTime.now,
  });

  final String room;

  /// Heures creuses du tarif, pour les repérer sur le cadran de 24 h.
  final OffPeak? offPeak;
  final SensorsController sensors;
  final HouseController house;

  /// Notes de la maison ; sans elles, la fiche n'en montre pas.
  final NotesController? notes;

  /// Suivi de séchage ; sans lui, la fiche n'en propose pas.
  final DryingController? drying;

  /// Budget de chantier ; sans lui, la fiche n'en montre pas.
  final SiteBudgetController? budget;

  /// Demande l'épinglage d'un raccourci vers la pièce ; sans lui, pas de bouton.
  final Future<bool> Function(String pRoom)? pinRoom;
  final BackgroundFiles? files;

  /// Enregistre un fichier ; sans lui, pas d'export PDF de la fiche.
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;

  /// Plan de la maison : avec lui, la fiche montre la pièce de dessus et de côté.
  final HousePlanController? plan;

  /// État des appareils posés, pour les foyers du champ de chaleur.
  final List<PlanDeviceInfo> Function()? deviceInfos;

  /// Commandes des appareils ; sans elles, la fiche ne montre pas leurs réglages.
  final PlanCommands? commands;

  /// Ce qui change l'état des appareils (clims, poêle) : la fiche se redessine avec lui.
  final Listenable? live;

  /// Favoris de l'accueil ; sans eux, la fiche n'a pas d'étoile.
  final DashboardPrefsController? favorites;
  final DateTime Function() clock;

  Future<void> _addNote(BuildContext pContext, String pRoom) async {
    final vInput = await showDialog<RoomNoteInput>(
      context: pContext,
      builder: (_) => RoomNoteDialog(photos: notes!.photos),
    );
    if (vInput != null) {
      await notes!.add(clock(), vInput.text, pRoom: pRoom, pPhoto: vInput.photo);
    }
  }

  /// Relevés du capteur de la pièce qui en a le plus : une courbe de refroidissement ne se mesure pas
  /// sur plusieurs capteurs mêlés, dont les relevés s'entrecroisent.
  List<Reading> _mainReadings(String pRoom) {
    var vBest = const <Reading>[];
    for (final vSensor in sensors.sensors) {
      if (inRoom(house.house.placeOf(vSensor.name), pRoom) &&
          vSensor.readings.length > vBest.length) {
        vBest = vSensor.readings;
      }
    }

    return vBest;
  }

  /// Miniature de la photo d'une note ; un toucher l'ouvre en grand.
  Widget? _notePhoto(BuildContext pContext, HouseNote pNote) {
    final vName = pNote.photo;
    final vPhotos = notes?.photos;
    if (vName == null || vPhotos == null) {
      return null;
    }

    return InkWell(
      key: Key('note-photo-$vName'),
      onTap: () => showDialog<void>(
        context: pContext,
        builder: (_) => Dialog(
          child: InteractiveViewer(child: Image(image: vPhotos.image(vName))),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image(image: vPhotos.image(vName), width: 48, height: 48, fit: BoxFit.cover),
      ),
    );
  }

  Future<void> _pin(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vAsked = await pinRoom!(room);
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(
      SnackBar(content: Text(vAsked ? vTexts.roomSheetPinAsked : vTexts.roomSheetPinFailed)),
    );
  }

  /// Fiche de la pièce en PDF, pour un devis ou un artisan.
  Future<void> _exportPdf(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vNow = clock();
    final vSheet = roomSheet(room, sensors.sensors, house.house, notes?.notes ?? const [], vNow);
    if (vSheet == null) {
      return;
    }
    final vFrom = DateTime(vNow.year, vNow.month, vNow.day - (vSheet.days - 1));
    final vDays = dailyAverages([
      for (final vSensor in sensors.sensors)
        if (inRoom(house.house.placeOf(vSensor.name), room))
          for (final vReading in vSensor.readings)
            if (!vReading.at.isBefore(vFrom)) vReading,
    ]);
    final vName =
        'home-piece-${room.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '')}.pdf';
    if (await saveFile!(
      vName,
      buildRoomSheetPdf(
        vSheet,
        vNow,
        pDays: vDays,
        pBudget: itemsOfRoom(budget?.items ?? const [], room),
        pPlanned: budget?.data.planned[room],
        pUnits: UnitsScope.of(pContext),
      ),
    )) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.roomSheetPdfSaved)));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vUnits = UnitsScope.of(pContext);
    final vNumber = NumberFormat('0.0', vLocale);
    final vDate = DateFormat.yMMMd(vLocale);
    final vTheme = Theme.of(pContext).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(vTexts.roomSheetTitle(room)),
        actions: [
          if (RoomIconsScope.maybeOf(pContext) != null)
            IconButton(
              key: const Key('sheet-room-icon'),
              tooltip: vTexts.roomIconChange,
              icon: RoomIcon(room, size: 24, color: IconTheme.of(pContext).color),
              onPressed: () => showRoomIconPicker(pContext, room),
            ),
          if (favorites != null)
            ListenableBuilder(
              listenable: favorites!,
              builder: (_, _) => IconButton(
                key: const Key('sheet-favorite'),
                tooltip: favorites!.isFavorite(roomFavorite(room))
                    ? vTexts.favoriteUnpin
                    : vTexts.favoritePin,
                icon: Icon(
                  favorites!.isFavorite(roomFavorite(room)) ? Icons.star : Icons.star_outline,
                ),
                onPressed: () => favorites!.toggleFavorite(roomFavorite(room)),
              ),
            ),
          if (pinRoom != null)
            IconButton(
              key: const Key('sheet-pin'),
              tooltip: vTexts.roomSheetPin,
              icon: const Icon(Icons.push_pin_outlined),
              onPressed: () => _pin(pContext),
            ),
          if (saveFile != null)
            IconButton(
              key: const Key('sheet-pdf'),
              tooltip: vTexts.roomSheetPdf,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              onPressed: () => _exportPdf(pContext),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([sensors, house, ?notes, ?budget, ?plan, ?live, ?favorites]),
        builder: (pContext, _) {
          final vSheet = roomSheet(
            room,
            sensors.sensors,
            house.house,
            notes?.notes ?? const [],
            clock(),
          );
          if (vSheet == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(vTexts.roomsEmpty, textAlign: TextAlign.center),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (vSheet.floor != null) Text(floorName(vTexts, vSheet.floor!)),
              const SizedBox(height: 8),
              RoomAlertList(
                alerts:
                    alertsByRoom(
                      dashboardAlerts(sensors.sensors, house.house, clock()),
                      house.house,
                    )[vSheet.room] ??
                    const [],
              ),
              if (commands != null)
                RoomDevicesSection(
                  devices: roomDevices(
                    plan?.plan ?? const HousePlan(),
                    deviceInfos?.call() ?? const [],
                    vSheet.room,
                  ),
                  commands: commands!,
                  favorites: favorites,
                ),
              Text(vTexts.roomSheetNow, style: vTheme.titleMedium),
              Text(
                vSheet.temp == null
                    ? vTexts.roomSheetNoReading
                    : vTexts.roomsReading(
                        vUnits.temp(vSheet.temp!),
                        vNumber.format(vSheet.humidity!),
                      ),
                key: const Key('sheet-now'),
              ),
              const SizedBox(height: 16),
              DashboardTitle(icon: Icons.schedule, text: vTexts.roomDialTitle),
              const SizedBox(height: 8),
              RoomDayDial(
                dial: dayDial([
                  for (final vSensor in sensors.sensors)
                    if (vSheet.sensors.contains(vSensor.name)) ...vSensor.readings,
                ], clock()),
                marks: dialMarks(clock(), pOffPeak: offPeak, pLocation: house.house.location),
              ),
              if (saveFile != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: CsvExportButton(
                    name: room,
                    saveFile: saveFile!,
                    csv: (pDays) =>
                        readingsCsv(roomReadings(sensors.sensors, vSheet.sensors), pDays: pDays),
                  ),
                ),
              Center(
                child: ChartLegend(
                  items: [
                    LegendItem(LegendMark.ramp, vTexts.legendTemp),
                    if (dialMarks(clock(), pOffPeak: offPeak, pLocation: house.house.location)
                        case final vMarks when !vMarks.isEmpty) ...[
                      if (vMarks.hasCheap)
                        LegendItem(LegendMark.line, vTexts.legendCheap, color: dialCheapColor),
                      if (vMarks.hasSun)
                        LegendItem(LegendMark.line, vTexts.legendDay, color: dialSunColor),
                    ],
                    LegendItem(LegendMark.outline, vTexts.legendNow),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (plan != null) ...[
                RoomViews(
                  plan: plan!.plan,
                  room: vSheet.room,
                  sensors: sensors.sensors,
                  house: house.house,
                  infos: deviceInfos?.call() ?? const [],
                  ceiling: vSheet.ceiling,
                ),
                const SizedBox(height: 16),
              ],
              Text(vTexts.roomSheetWeek(vSheet.days), style: vTheme.titleMedium),
              Text(
                vSheet.tempMin == null
                    ? vTexts.roomSheetNoWeek
                    : vTexts.roomSheetWeekValues(
                        vUnits.temp(vSheet.tempMin!),
                        vUnits.temp(vSheet.tempMax!),
                        vUnits.temp(vSheet.tempMean!),
                        vSheet.readingCount,
                      ),
                key: const Key('sheet-week'),
              ),
              const SizedBox(height: 16),
              if (vSheet.area == null && vSheet.ceiling == null)
                Text(vTexts.roomSheetNoSize, key: const Key('sheet-no-size'))
              else ...[
                Text(
                  vSheet.area != null && vSheet.ceiling != null
                      ? vTexts.roomSheetSize(
                          vNumber.format(vSheet.area!),
                          vNumber.format(vSheet.ceiling!),
                        )
                      : vSheet.area != null
                      ? vTexts.roomSheetArea(vNumber.format(vSheet.area!))
                      : vTexts.roomSheetCeiling(vNumber.format(vSheet.ceiling!)),
                  key: const Key('sheet-size'),
                ),
                if (vSheet.volume != null)
                  Text(vTexts.roomSheetVolume(vNumber.format(vSheet.volume!))),
              ],
              const SizedBox(height: 8),
              Text(vTexts.roomSheetSensors(vSheet.sensors.join(', '))),
              SeasonCompareSection(
                readings: [
                  for (final vSensor in sensors.sensors)
                    if (inRoom(house.house.placeOf(vSensor.name), vSheet.room)) ...vSensor.readings,
                ],
                now: clock(),
              ),
              const SizedBox(height: 16),
              RoomCoolingSection(readings: _mainReadings(vSheet.room), now: clock()),
              if (drying != null) ...[
                const SizedBox(height: 16),
                DryingSection(
                  room: vSheet.room,
                  readings: [
                    for (final vSensor in sensors.sensors)
                      if (inRoom(house.house.placeOf(vSensor.name), vSheet.room))
                        ...vSensor.readings,
                  ],
                  controller: drying!,
                  now: clock(),
                  files: files,
                ),
              ],
              if (budget != null) ...[
                const SizedBox(height: 16),
                SiteBudgetSection(
                  room: vSheet.room,
                  controller: budget!,
                  now: clock(),
                  saveFile: saveFile,
                ),
                RoomCoursesSection(room: vSheet.room, controller: budget!),
              ],
              if (notes != null) ...[
                const SizedBox(height: 16),
                Text(vTexts.roomSheetNotes, style: vTheme.titleMedium),
                if (vSheet.notes.isEmpty)
                  Text(vTexts.roomSheetNotesEmpty, key: const Key('sheet-notes-empty')),
                for (final vNote in vSheet.notes)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(vNote.text),
                    subtitle: Text(vDate.format(vNote.at)),
                    trailing: _notePhoto(pContext, vNote),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    key: const Key('sheet-note-add'),
                    onPressed: () => _addNote(pContext, vSheet.room),
                    child: ActionLabel(Icons.add, vTexts.roomSheetNoteAdd),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
