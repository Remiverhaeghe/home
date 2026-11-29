import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/room_sheet.dart';
import '../state/drying_controller.dart';
import '../state/house_controller.dart';
import '../state/notes_controller.dart';
import '../state/sensors_controller.dart';
import 'drying_section.dart';
import 'house_screen.dart' show floorName;
import 'room_note_dialog.dart';
import 'units_scope.dart';

/// Fiche d'une pièce : mesure du moment, extrêmes de la semaine, dimensions, capteurs et notes.
class RoomSheetScreen extends StatelessWidget {
  const RoomSheetScreen({
    super.key,
    required this.room,
    required this.sensors,
    required this.house,
    this.notes,
    this.drying,
    this.clock = DateTime.now,
  });

  final String room;
  final SensorsController sensors;
  final HouseController house;

  /// Notes de la maison ; sans elles, la fiche n'en montre pas.
  final NotesController? notes;

  /// Suivi de séchage ; sans lui, la fiche n'en propose pas.
  final DryingController? drying;
  final DateTime Function() clock;

  Future<void> _addNote(BuildContext pContext, String pRoom) async {
    final vText = await showDialog<String>(
      context: pContext,
      builder: (_) => const RoomNoteDialog(),
    );
    if (vText != null) {
      await notes!.add(clock(), vText, pRoom: pRoom);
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
      appBar: AppBar(title: Text(vTexts.roomSheetTitle(room))),
      body: ListenableBuilder(
        listenable: Listenable.merge([sensors, house, ?notes]),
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
                ),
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
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    key: const Key('sheet-note-add'),
                    onPressed: () => _addNote(pContext, vSheet.room),
                    child: Text(vTexts.roomSheetNoteAdd),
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
