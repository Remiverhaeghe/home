import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/site_budget.dart';
import 'package:home/logic/notes.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/room_icons_controller.dart';
import 'package:home/ui/room_icons_scope.dart';
import 'package:home/state/dashboard_prefs_controller.dart';
import 'package:home/state/notes_controller.dart';
import 'package:home/state/pellet_controller.dart';
import 'package:home/state/plan_devices.dart';
import 'package:home/state/site_budget_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/dashboard_prefs_store.dart';
import 'package:home/storage/note_photos.dart';
import 'package:home/storage/pellet_store.dart';
import 'package:home/storage/notes_store.dart';
import 'package:home/storage/quote_files.dart';
import 'package:home/storage/site_budget_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/room_sheet_screen.dart';

import '../support/fake_pellet.dart';
import '../support/localized.dart';

/// Surface haute : les sections du bas de la fiche sont dans une liste paresseuse, absentes si
/// elles sont hors de l'écran.
void _tall(WidgetTester pTester) {
  pTester.view.physicalSize = const Size(800, 4000);
  pTester.view.devicePixelRatio = 1;
  addTearDown(pTester.view.reset);
}

/// Ouvre le menu « ⋮ » de la fiche et choisit une entrée.
Future<void> _more(WidgetTester pTester, String pKey) async {
  await pTester.tap(find.byKey(const Key('sheet-more')));
  await pTester.pumpAndSettle();
  await pTester.tap(find.byKey(Key(pKey)));
}

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  Future<(SensorsController, HouseController)> build({bool pSized = true}) async {
    final vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'a',
          readings: [
            for (var vHour = 5; vHour > 0; vHour--)
              Reading(
                at: vNow.subtract(Duration(hours: vHour)),
                temp: 18 + vHour.toDouble(),
                humidity: 50,
              ),
          ],
        ),
      ]),
    );
    await vSensors.load();
    final vHouse = HouseController(
      MemoryHouseStore(
        House(
          places: {
            'a': SensorPlace(
              room: 'Salon',
              floor: 0,
              area: pSized ? 25 : null,
              ceiling: pSized ? 2.5 : null,
            ),
          },
        ),
      ),
    );
    await vHouse.load();

    return (vSensors, vHouse);
  }

  testWidgets('la fiche montre le cadran des 24 dernières heures', (pTester) async {
    final (vSensors, vHouse) = await build();

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(room: 'Salon', sensors: vSensors, house: vHouse, clock: () => vNow),
      ),
    );

    expect(find.text('Les 24 dernières heures'), findsOneWidget);
    expect(find.byKey(const Key('room-day-bars')), findsOneWidget);
    expect(find.textContaining('23,0 °C'), findsWidgets);
  });

  testWidgets('la fiche propose de changer l\'icône de la pièce', (pTester) async {
    final (vSensors, vHouse) = await build();
    final vIcons = RoomIconsController();

    await pTester.pumpWidget(
      localized(
        RoomIconsScope(
          controller: vIcons,
          child: RoomSheetScreen(
            room: 'Salon',
            sensors: vSensors,
            house: vHouse,
            clock: () => vNow,
          ),
        ),
      ),
    );
    await pTester.tap(find.byKey(const Key('sheet-room-icon')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('room-icon-library')));
    await pTester.pumpAndSettle();

    expect(vIcons.iconOf('Salon').name, 'library');
  });

  testWidgets('la fiche montre le moment, la semaine et les dimensions', (pTester) async {
    final (vSensors, vHouse) = await build();

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(room: 'Salon', sensors: vSensors, house: vHouse, clock: () => vNow),
      ),
    );

    expect(find.text('Fiche : Salon'), findsOneWidget);
    expect(find.text('Rez-de-chaussée'), findsOneWidget);
    expect(find.byKey(const Key('sheet-now')).evaluate(), isNotEmpty);
    expect(find.textContaining('19,0 °C'), findsWidgets);
    expect(find.textContaining('de 19,0 °C à 23,0 °C'), findsOneWidget);
    expect(find.textContaining('5 relevés'), findsOneWidget);
    expect(find.text('25,0 m² sous 2,5 m de plafond'), findsOneWidget);
    expect(find.textContaining('62,5 m³'), findsOneWidget);
    expect(find.text('Capteurs : a'), findsOneWidget);
    // Sans contrôleur de notes, pas de section de notes
    expect(find.text('Notes et chantiers'), findsNothing);
  });

  testWidgets('sans dimensions, la fiche dit où les saisir', (pTester) async {
    final (vSensors, vHouse) = await build(pSized: false);

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(room: 'Salon', sensors: vSensors, house: vHouse, clock: () => vNow),
      ),
    );

    expect(find.byKey(const Key('sheet-no-size')), findsOneWidget);
  });

  testWidgets('une note ajoutée sur la fiche est rangée avec la pièce', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 4000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final (vSensors, vHouse) = await build();
    final vStore = MemoryNotesStore([
      HouseNote(at: DateTime(2026, 10, 1), text: 'Fenêtre changée', room: 'salon'),
    ]);
    final vNotes = NotesController(vStore);
    await vNotes.load();

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          notes: vNotes,
          clock: () => vNow,
        ),
      ),
    );
    expect(find.text('Fenêtre changée'), findsOneWidget);

    await pTester.ensureVisible(find.byKey(const Key('sheet-note-add')));
    await pTester.tap(find.byKey(const Key('sheet-note-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('room-note-text')), 'Peinture refaite');
    await pTester.tap(find.byKey(const Key('room-note-save')));
    await pTester.pumpAndSettle();

    expect(find.text('Peinture refaite'), findsOneWidget);
    expect(vStore.saved.first.room, 'Salon');
    expect(vStore.saved.first.at, DateTime(2026, 11, 29));
  });

  testWidgets('une photo jointe à une note s\'affiche en miniature sur la fiche', (pTester) async {
    _tall(pTester);
    final (vSensors, vHouse) = await build();
    final vStore = MemoryNotesStore();
    final vPhotos = MemoryNotePhotos(['note-7.jpg']);
    final vNotes = NotesController(vStore, photos: vPhotos);
    await vNotes.load();

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          notes: vNotes,
          clock: () => vNow,
        ),
      ),
    );
    await pTester.ensureVisible(find.byKey(const Key('sheet-note-add')));
    await pTester.tap(find.byKey(const Key('sheet-note-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('room-note-text')), 'Mur refait');
    await pTester.tap(find.byKey(const Key('room-note-photo')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('room-note-preview')), findsOneWidget);
    await pTester.tap(find.byKey(const Key('room-note-save')));
    await pTester.pumpAndSettle();

    expect(vStore.saved.first.photo, 'note-7.jpg');
    expect(find.byKey(const Key('note-photo-note-7.jpg')), findsOneWidget);
  });

  testWidgets('annuler la note efface la photo qui vient d\'être prise', (pTester) async {
    _tall(pTester);
    final (vSensors, vHouse) = await build();
    final vPhotos = MemoryNotePhotos(['note-8.jpg']);
    final vNotes = NotesController(MemoryNotesStore(), photos: vPhotos);
    await vNotes.load();

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          notes: vNotes,
          clock: () => vNow,
        ),
      ),
    );
    await pTester.ensureVisible(find.byKey(const Key('sheet-note-add')));
    await pTester.tap(find.byKey(const Key('sheet-note-add')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('room-note-photo')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('room-note-cancel')));
    await pTester.pumpAndSettle();

    expect(vPhotos.deleted, ['note-8.jpg']);
    expect(vNotes.notes, isEmpty);
  });

  testWidgets('une dépense saisie sur la fiche est rangée avec la pièce et totalisée', (
    pTester,
  ) async {
    _tall(pTester);
    final (vSensors, vHouse) = await build();
    final vStore = MemorySiteBudgetStore();
    final vBudget = SiteBudgetController(vStore);
    await vBudget.load();

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          budget: vBudget,
          clock: () => vNow,
        ),
      ),
    );
    expect(find.byKey(const Key('budget-empty')), findsOneWidget);

    await pTester.ensureVisible(find.byKey(const Key('budget-add')));
    await pTester.tap(find.byKey(const Key('budget-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('budget-label')), 'Parquet');
    await pTester.enterText(find.byKey(const Key('budget-amount')), '600,5');
    await pTester.tap(find.byKey(const Key('budget-save')));
    await pTester.pumpAndSettle();

    expect(find.text('Parquet'), findsOneWidget);
    expect(find.textContaining('600'), findsWidgets);
    expect(vStore.saved.items.single.room, 'Salon');
    expect(vStore.saved.items.single.amount, 600.5);

    await pTester.tap(find.byIcon(Icons.delete_outline));
    await pTester.pumpAndSettle();
    expect(vStore.saved.items, isEmpty);
    expect(find.byKey(const Key('budget-empty')), findsOneWidget);
  });

  testWidgets('un devis joint à la dépense se garde, se sort, et part avec elle', (pTester) async {
    _tall(pTester);
    final (vSensors, vHouse) = await build();
    final vStore = MemorySiteBudgetStore();
    final vQuotes = MemoryQuoteFiles(['devis-3.pdf']);
    final vBudget = SiteBudgetController(vStore, quotes: vQuotes);
    await vBudget.load();
    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          budget: vBudget,
          clock: () => vNow,
        ),
      ),
    );

    await pTester.ensureVisible(find.byKey(const Key('budget-add')));
    await pTester.tap(find.byKey(const Key('budget-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('budget-label')), 'Artisan');
    await pTester.enterText(find.byKey(const Key('budget-amount')), '900');
    await pTester.tap(find.byKey(const Key('budget-quote')));
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('budget-quote-attached')), findsOneWidget);
    await pTester.tap(find.byKey(const Key('budget-save')));
    await pTester.pumpAndSettle();

    final vItem = vStore.saved.items.single;
    expect(vItem.quote, 'devis-3.pdf');
    await pTester.tap(find.byKey(Key('budget-quote-open-${vItem.id}')));
    await pTester.pumpAndSettle();
    expect(vQuotes.exported, ['devis-3.pdf']);
    expect(find.text('Copie du devis enregistrée.'), findsOneWidget);

    await pTester.tap(find.byIcon(Icons.delete_outline));
    await pTester.pumpAndSettle();
    expect(vQuotes.deleted, ['devis-3.pdf']);
    expect(vStore.saved.items, isEmpty);
  });

  testWidgets('annuler la dépense efface le devis qui vient d\'être joint', (pTester) async {
    _tall(pTester);
    final (vSensors, vHouse) = await build();
    final vQuotes = MemoryQuoteFiles(['devis-4.pdf', 'devis-5.pdf', 'devis-6.pdf']);
    final vBudget = SiteBudgetController(MemorySiteBudgetStore(), quotes: vQuotes);
    await vBudget.load();
    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          budget: vBudget,
          clock: () => vNow,
        ),
      ),
    );

    await pTester.ensureVisible(find.byKey(const Key('budget-add')));
    await pTester.tap(find.byKey(const Key('budget-add')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('budget-quote')));
    await pTester.pumpAndSettle();
    // Un second devis remplace le premier, qui est effacé
    await pTester.tap(find.byKey(const Key('budget-quote')));
    await pTester.pumpAndSettle();
    expect(vQuotes.deleted, ['devis-4.pdf']);
    await pTester.tap(find.byKey(const Key('budget-quote-remove')));
    await pTester.pumpAndSettle();
    expect(vQuotes.deleted, ['devis-4.pdf', 'devis-5.pdf']);
    expect(find.byKey(const Key('budget-quote-attached')), findsNothing);

    await pTester.tap(find.byKey(const Key('budget-quote')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('budget-cancel')));
    await pTester.pumpAndSettle();

    expect(vQuotes.deleted, ['devis-4.pdf', 'devis-5.pdf', 'devis-6.pdf']);
    expect(vBudget.items, isEmpty);
  });

  testWidgets('un montant invalide n\'enregistre rien', (pTester) async {
    _tall(pTester);
    final (vSensors, vHouse) = await build();
    final vStore = MemorySiteBudgetStore();
    final vBudget = SiteBudgetController(vStore);
    await vBudget.load();
    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          budget: vBudget,
          clock: () => vNow,
        ),
      ),
    );
    await pTester.ensureVisible(find.byKey(const Key('budget-add')));
    await pTester.tap(find.byKey(const Key('budget-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('budget-label')), 'Colle');
    await pTester.enterText(find.byKey(const Key('budget-amount')), 'abc');
    await pTester.tap(find.byKey(const Key('budget-save')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('budget-save')), findsOneWidget);
    expect(vStore.saved.items, isEmpty);
  });

  testWidgets('le budget prévu, la nature et le reste se saisissent sur la fiche', (pTester) async {
    _tall(pTester);
    final (vSensors, vHouse) = await build();
    final vStore = MemorySiteBudgetStore();
    final vBudget = SiteBudgetController(vStore);
    await vBudget.load();
    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          budget: vBudget,
          clock: () => vNow,
        ),
      ),
    );

    await pTester.ensureVisible(find.byKey(const Key('budget-plan')));
    await pTester.tap(find.byKey(const Key('budget-plan')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('budget-planned-amount')), '500');
    await pTester.tap(find.byKey(const Key('budget-planned-save')));
    await pTester.pumpAndSettle();
    expect(vStore.saved.planned, {'Salon': 500});

    await pTester.ensureVisible(find.byKey(const Key('budget-add')));
    await pTester.tap(find.byKey(const Key('budget-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('budget-label')), 'Parquet');
    await pTester.enterText(find.byKey(const Key('budget-amount')), '600');
    await pTester.tap(find.byKey(const Key('budget-kind')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Matériaux').last);
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('budget-save')));
    await pTester.pumpAndSettle();

    expect(vStore.saved.items.single.kind, ExpenseKind.materials);
    expect(find.textContaining('Dépassé de 100,00'), findsOneWidget);
  });

  testWidgets('l\'export CSV des dépenses part dans un fichier', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final (vSensors, vHouse) = await build();
    final vBudget = SiteBudgetController(
      MemorySiteBudgetStore(
        SiteBudgetData(
          items: [
            BudgetItem(at: DateTime(2026, 11, 20), room: 'Salon', label: 'Colle', amount: 12),
          ],
        ),
      ),
    );
    await vBudget.load();
    String? vName;
    String? vContent;
    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          budget: vBudget,
          saveFile: (pName, pBytes) async {
            vName = pName;
            vContent = utf8.decode(pBytes);

            return true;
          },
          clock: () => vNow,
        ),
      ),
    );
    await pTester.ensureVisible(find.byKey(const Key('budget-csv')));
    await pTester.tap(find.byKey(const Key('budget-csv')));
    await pTester.pumpAndSettle();

    expect(vName, 'home-budget-chantier.csv');
    expect(vContent, contains('2026-11-20;Salon;other;Colle;12,00'));
    expect(find.text('Dépenses exportées.'), findsOneWidget);
  });

  testWidgets('le bouton d\'épinglage demande le raccourci de la pièce', (pTester) async {
    final (vSensors, vHouse) = await build();
    final vAsked = <String>[];
    var vOk = true;
    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          pinRoom: (pRoom) async {
            vAsked.add(pRoom);

            return vOk;
          },
          clock: () => vNow,
        ),
      ),
    );

    await _more(pTester, 'sheet-pin');
    await pTester.pumpAndSettle();
    expect(vAsked, ['Salon']);
    expect(find.text('Android demande de confirmer l\'ajout du raccourci.'), findsOneWidget);

    vOk = false;
    await _more(pTester, 'sheet-pin');
    await pTester.pumpAndSettle();
    expect(find.text('Le raccourci n\'a pas pu être demandé.'), findsOneWidget);
  });

  testWidgets('sans fonction d\'épinglage, le bouton n\'existe pas', (pTester) async {
    final (vSensors, vHouse) = await build();
    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(room: 'Salon', sensors: vSensors, house: vHouse, clock: () => vNow),
      ),
    );

    expect(find.byKey(const Key('sheet-pin')), findsNothing);
  });

  testWidgets('une pièce sans capteur n\'a pas de fiche', (pTester) async {
    final (vSensors, vHouse) = await build();

    await pTester.pumpWidget(
      localized(RoomSheetScreen(room: 'Cave', sensors: vSensors, house: vHouse, clock: () => vNow)),
    );

    expect(find.textContaining('Range les capteurs dans des pièces'), findsOneWidget);
  });

  testWidgets('la fiche s\'exporte en PDF avec ses dimensions et ses notes', (pTester) async {
    final (vSensors, vHouse) = await build();
    final vNotes = NotesController(
      MemoryNotesStore([
        HouseNote(at: DateTime(2026, 11, 20), text: 'Plinthes posées', room: 'Salon'),
      ]),
    );
    await vNotes.load();
    String? vName;
    Uint8List? vBytes;

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          notes: vNotes,
          clock: () => vNow,
          saveFile: (pName, pBytes) async {
            vName = pName;
            vBytes = pBytes;

            return true;
          },
        ),
      ),
    );
    await _more(pTester, 'sheet-pdf');
    await pTester.pump();

    final vText = latin1.decode(vBytes!);
    expect(vName, 'home-piece-salon.pdf');
    expect(vText, contains('(Pi\xE8ce : Salon)'));
    expect(vText, contains('Surface 25,0 m'));
    expect(vText, contains('volume 62,5'));
    expect(vText, contains('Temp\xE9rature moyenne par jour'));
    expect(vText, contains('20/11/2026 : Plinthes pos'));
    expect(find.text('Fiche enregistrée.'), findsOneWidget);
  });

  testWidgets('sans moyen d\'enregistrer, pas de bouton PDF', (pTester) async {
    final (vSensors, vHouse) = await build();

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(room: 'Salon', sensors: vSensors, house: vHouse, clock: () => vNow),
      ),
    );

    expect(find.byKey(const Key('sheet-pdf')), findsNothing);
  });

  testWidgets('la fiche montre les alertes de la pièce', (pTester) async {
    final vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'a',
          readings: [Reading(at: vNow.subtract(const Duration(hours: 1)), temp: 2, humidity: 50)],
        ),
      ]),
    );
    await vSensors.load();
    final vHouse = HouseController(
      MemoryHouseStore(const House(places: {'a': SensorPlace(room: 'Cave', floor: -1)})),
    );
    await vHouse.load();

    await pTester.pumpWidget(
      localized(RoomSheetScreen(room: 'Cave', sensors: vSensors, house: vHouse, clock: () => vNow)),
    );

    expect(find.byKey(const Key('room-alert-a|frost')), findsOneWidget);
  });

  testWidgets('la fiche montre les appareils de la pièce et leurs commandes', (pTester) async {
    _tall(pTester);
    final (vSensors, vHouse) = await build();
    final vPellet = PelletController(
      MemoryPelletStore(
        const PelletStove(name: 'Poêle', host: '192.168.1.60', serial: 'S', password: 'P'),
      ),
      FakePelletLink(),
    );
    await vPellet.load();
    const vInfos = [
      PlanDeviceInfo(
        kind: PlanDeviceKind.stove,
        ref: 'poele',
        name: 'Poêle',
        on: true,
        target: 20,
        room: 'Salon',
      ),
      PlanDeviceInfo(
        kind: PlanDeviceKind.clim,
        ref: '10.0.0.9',
        name: 'Clim chambre',
        on: false,
        room: 'Chambre',
      ),
    ];

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          deviceInfos: () => vInfos,
          commands: PlanCommands(pellet: vPellet),
          clock: () => vNow,
        ),
      ),
    );

    expect(find.byKey(const Key('room-devices')), findsOneWidget);
    expect(find.byKey(const Key('room-device-poele')), findsOneWidget);
    expect(find.byKey(const Key('room-device-poele-power')), findsOneWidget);
    expect(find.byKey(const Key('room-device-poele-raise')), findsOneWidget);
    expect(find.byKey(const Key('room-device-10.0.0.9')), findsNothing);
  });

  testWidgets('sans commandes ni appareil, la fiche n\'a pas de section appareils', (
    pTester,
  ) async {
    final (vSensors, vHouse) = await build();

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(room: 'Salon', sensors: vSensors, house: vHouse, clock: () => vNow),
      ),
    );

    expect(find.byKey(const Key('room-devices')), findsNothing);
  });

  testWidgets('l\'étoile de la fiche épingle la pièce et ses appareils sur l\'accueil', (
    pTester,
  ) async {
    _tall(pTester);
    final (vSensors, vHouse) = await build();
    final vPrefs = DashboardPrefsController(MemoryDashboardPrefsStore());
    await vPrefs.load();
    final vPellet = PelletController(
      MemoryPelletStore(
        const PelletStove(name: 'Poêle', host: '192.168.1.60', serial: 'S', password: 'P'),
      ),
      FakePelletLink(),
    );
    await vPellet.load();

    await pTester.pumpWidget(
      localized(
        RoomSheetScreen(
          room: 'Salon',
          sensors: vSensors,
          house: vHouse,
          deviceInfos: () => const [
            PlanDeviceInfo(
              kind: PlanDeviceKind.stove,
              ref: 'poele',
              name: 'Poêle',
              on: true,
              room: 'Salon',
            ),
          ],
          commands: PlanCommands(pellet: vPellet),
          favorites: vPrefs,
          clock: () => vNow,
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('sheet-favorite')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('room-device-poele-favorite')));
    await pTester.pump();

    expect(vPrefs.isFavorite('piece:Salon'), isTrue);
    expect(vPrefs.isFavorite('appareil:stove:poele'), isTrue);
    expect(find.byIcon(Icons.star), findsNWidgets(2));

    await pTester.tap(find.byKey(const Key('sheet-favorite')));
    await pTester.pump();
    expect(vPrefs.isFavorite('piece:Salon'), isFalse);
  });
}
