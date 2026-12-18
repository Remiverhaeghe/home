import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reminders.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/reminders_screen.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 10, 9);
  late Directory vFolder;
  late BackgroundFiles vFiles;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_reminders');
    vFiles = BackgroundFiles(vFolder);
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> settle(WidgetTester pTester) async {
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  Future<void> open(WidgetTester pTester) async {
    await pTester.pumpWidget(localized(RemindersScreen(files: vFiles, clock: () => vNow)));
    await settle(pTester);
  }

  testWidgets('sans rappel, l\'écran invite à en ajouter', (pTester) async {
    await open(pTester);

    expect(find.textContaining('Aucun rappel'), findsOneWidget);
  });

  testWidgets('un rappel ajouté est rangé dans le fichier du service', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('reminder-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('reminder-name')), 'Filtres du salon');
    await pTester.enterText(find.byKey(const Key('reminder-days')), '30');
    await pTester.tap(find.byKey(const Key('reminder-save')));
    await pTester.pumpAndSettle();
    await settle(pTester);

    final vSaved = await pTester.runAsync(vFiles.loadReminders);
    expect(vSaved, hasLength(1));
    expect(vSaved!.single.everyDays, 30);
    expect(find.text('Filtres du salon'), findsOneWidget);
    expect(find.textContaining('Dans 30 jours'), findsOneWidget);
  });

  testWidgets('un rappel échu le dit, et « fait » repart d\'aujourd\'hui', (pTester) async {
    await pTester.runAsync(
      () => vFiles.saveReminders([
        Reminder(name: 'Piles', everyDays: 10, lastDone: DateTime(2026, 11, 28)),
      ]),
    );
    await open(pTester);
    expect(find.textContaining('À faire depuis 2 jours'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('reminder-done-0')));
    await settle(pTester);

    final vSaved = await pTester.runAsync(vFiles.loadReminders);
    expect(vSaved!.single.lastDone, vNow);
    expect(find.textContaining('Dans 10 jours'), findsOneWidget);
  });

  testWidgets('supprimer retire le rappel', (pTester) async {
    await pTester.runAsync(
      () => vFiles.saveReminders([Reminder(name: 'Piles', everyDays: 10, lastDone: vNow)]),
    );
    await open(pTester);

    await pTester.tap(find.byKey(const Key('reminder-delete-0')));
    await settle(pTester);

    expect(await pTester.runAsync(vFiles.loadReminders), isEmpty);
    expect(find.text('Piles'), findsNothing);
  });

  testWidgets('chaque « fait » s\'écrit dans le carnet, avec le rythme réel', (pTester) async {
    await pTester.runAsync(
      () => vFiles.saveReminders([
        Reminder(name: 'Filtres', everyDays: 30, lastDone: DateTime(2026, 10, 1)),
      ]),
    );
    await pTester.runAsync(
      () => File(
        '${vFolder.path}/carnet-entretien.json',
      ).writeAsString('[{"nom":"Filtres","le":"2026-09-10T09:00:00.000"}]'),
    );
    await open(pTester);
    expect(find.textContaining('Filtres · '), findsOneWidget);

    await pTester.tap(find.byKey(const Key('reminder-done-0')));
    await settle(pTester);

    // Les écritures sont de vrais fichiers : on attend le carnet jusqu'à deux secondes
    var vText = '';
    for (var vTry = 0; vTry < 40 && !vText.contains('2026-12-10'); vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      vText =
          await pTester.runAsync(
            () => File('${vFolder.path}/carnet-entretien.json').readAsString(),
          ) ??
          '';
    }
    await settle(pTester);
    expect(vText, contains('2026-12-10'));
    expect(find.textContaining('Filtres · '), findsNWidgets(2));
    expect(find.textContaining('fait en pratique tous les 91 jours'), findsOneWidget);
  });

  testWidgets('sans entretien fait, le carnet le dit', (pTester) async {
    await pTester.runAsync(
      () => vFiles.saveReminders([Reminder(name: 'Piles', everyDays: 10, lastDone: vNow)]),
    );
    await open(pTester);

    expect(find.textContaining('Rien de noté'), findsOneWidget);
  });

  testWidgets('un rappel selon le poêle s\'ajoute avec ses heures et dit ce qui reste', (
    pTester,
  ) async {
    await pTester.runAsync(
      () => File(
        '${vFolder.path}/marche-poele.json',
      ).writeAsString('{"version":1,"jours":{"2026-12-08":600}}'),
    );
    await open(pTester);

    await pTester.tap(find.byKey(const Key('reminder-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('reminder-name')), 'Vider le cendrier');
    await pTester.tap(find.byKey(const Key('reminder-usage')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('reminder-days')), '50');
    await pTester.tap(find.byKey(const Key('reminder-save')));
    await pTester.pumpAndSettle();
    await settle(pTester);

    final vSaved = await pTester.runAsync(vFiles.loadReminders);
    expect(vSaved!.single.everyHours, 50);
    expect(find.textContaining('Toutes les 50 h de marche'), findsOneWidget);
    // Créé aujourd'hui : la marche d'avant ne compte pas
    expect(find.textContaining('Encore 50 h de marche'), findsOneWidget);
  });

  testWidgets('un rappel d\'usage dépassé le dit', (pTester) async {
    await pTester.runAsync(
      () => File(
        '${vFolder.path}/marche-poele.json',
      ).writeAsString('{"version":1,"jours":{"2026-12-08":3300}}'),
    );
    await pTester.runAsync(
      () => vFiles.saveReminders([
        Reminder.usage(name: 'Brasero', pHours: 50, lastDone: DateTime(2026, 12, 1)),
      ]),
    );
    await open(pTester);

    expect(find.textContaining('5 h de marche de trop'), findsOneWidget);
  });

  testWidgets('envoyer à Jalon écrit le fichier d\'échange', (pTester) async {
    await pTester.runAsync(
      () => vFiles.saveReminders([
        Reminder(name: 'Filtres clim', everyDays: 90, lastDone: DateTime(2026, 11, 2)),
      ]),
    );
    String? vName;
    String? vText;
    await pTester.pumpWidget(
      localized(
        RemindersScreen(
          files: vFiles,
          clock: () => vNow,
          saveFile: (pName, Uint8List pBytes) async {
            vName = pName;
            vText = utf8.decode(pBytes);

            return true;
          },
        ),
      ),
    );
    await settle(pTester);

    await pTester.tap(find.byKey(const Key('reminders-share-jalon')));
    await pTester.pump();

    expect(vName, 'home-entretien.json');
    expect(vText, contains('"id": "home:filtres-clim"'));
    expect(find.textContaining('ouvre-le dans Jalon'), findsOneWidget);
  });

  testWidgets('l\'entretien d\'un fichier Jalon s\'ajoute aux rappels', (pTester) async {
    await pTester.pumpWidget(
      localized(
        RemindersScreen(
          files: vFiles,
          clock: () => vNow,
          pickFile: () async => jsonEncode({
            'format': 'jalon-echeances',
            'version': 1,
            'source': 'jalon',
            'items': [
              {'id': 'jalon:1', 'family': 'upkeep', 'name': 'Chaudière', 'everyMonths': 12},
            ],
          }),
        ),
      ),
    );
    await settle(pTester);

    await pTester.tap(find.byKey(const Key('reminders-import-jalon')));
    await settle(pTester);

    expect(find.text('Chaudière'), findsOneWidget);
    expect(find.text('1 entretien ajouté.'), findsOneWidget);
    final vSaved = await pTester.runAsync(vFiles.loadReminders);
    expect(vSaved!.single.name, 'Chaudière');
  });
}
