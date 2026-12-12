import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/archive_crypto.dart';
import 'package:home/logic/data_tools.dart';
import 'package:home/logic/backup.dart';
import 'package:home/logic/backup_crypto.dart';
import 'package:home/logic/climate_exchange.dart';
import 'package:home/logic/reading.dart';
import 'package:home/storage/backup_files.dart';
import 'package:home/ui/backup_screen.dart';

import '../support/localized.dart';

void main() {
  late Directory vFolder;
  late BackupFiles vFiles;
  String? vPicked;
  String? vSavedName;
  Uint8List? vSavedBytes;
  var vRestoredCalls = 0;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_backup_ui');
    vFiles = BackupFiles(vFolder);
    vPicked = null;
    vSavedName = null;
    vSavedBytes = null;
    vRestoredCalls = 0;
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> open(WidgetTester pTester) => pTester.pumpWidget(
    localized(
      BackupScreen(
        files: vFiles,
        pickFile: () async => vPicked,
        saveFile: (pName, pBytes) async {
          vSavedName = pName;
          vSavedBytes = pBytes;

          return true;
        },
        onRestored: () async => vRestoredCalls++,
        clock: () => DateTime(2026, 11, 27, 21),
      ),
    ),
  );

  testWidgets('la sauvegarde contient les fichiers présents et porte la date', (pTester) async {
    File('${vFolder.path}/maison.json').writeAsStringSync('{"a":1}');
    await open(pTester);

    await pTester.runAsync(() async {
      await pTester.tap(find.text('Enregistrer une sauvegarde'));
      // La lecture des fichiers est réelle : on attend la sauvegarde plutôt qu'un délai fixe
      final vMark = File('${vFolder.path}/derniere-sauvegarde.txt');
      for (var vTry = 0; vTry < 100 && !(vSavedName != null && vMark.existsSync()); vTry++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await pTester.pumpAndSettle();

    expect(vSavedName, 'home-sauvegarde-2026-11-27.json');
    expect(parseBackup(utf8.decode(vSavedBytes!)).backup?.files, {'maison.json': '{"a":1}'});
    expect(find.text('Sauvegarde enregistrée.'), findsOneWidget);
  });

  testWidgets('un fichier qui n\'est pas une sauvegarde est refusé', (pTester) async {
    vPicked = '{"autre":1}';
    await open(pTester);

    await pTester.tap(find.text('Restaurer une sauvegarde'));
    await pTester.pumpAndSettle();

    expect(find.textContaining('n\'est pas une sauvegarde de Home'), findsOneWidget);
    expect(vRestoredCalls, 0);
  });

  testWidgets('la restauration demande confirmation puis relit les données', (pTester) async {
    vPicked = backupJson({'maison.json': '{"neuf":true}'}, DateTime(2026, 11, 1));
    await open(pTester);

    await pTester.tap(find.text('Restaurer une sauvegarde'));
    await pTester.pumpAndSettle();
    expect(find.text('Restaurer cette sauvegarde ?'), findsOneWidget);

    await pTester.tap(find.widgetWithText(FilledButton, 'Restaurer'));
    await pTester.pump();
    final vTarget = File('${vFolder.path}/maison.json');
    for (var vTry = 0; vTry < 100 && !vTarget.existsSync(); vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
    await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await pTester.pumpAndSettle();

    expect(File('${vFolder.path}/maison.json').readAsStringSync(), '{"neuf":true}');
    expect(vRestoredCalls, 1);
    expect(find.text('1 fichiers restaurés.'), findsOneWidget);
  });

  testWidgets('annuler la confirmation ne touche à rien', (pTester) async {
    vPicked = backupJson({'maison.json': '{"neuf":true}'}, DateTime(2026, 11, 1));
    await open(pTester);

    await pTester.tap(find.text('Restaurer une sauvegarde'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Annuler'));
    await pTester.pumpAndSettle();

    expect(File('${vFolder.path}/maison.json').existsSync(), isFalse);
    expect(vRestoredCalls, 0);
  });

  // Les fichiers se lisent en plusieurs temps : chaque suite doit repasser par l'horloge de test
  Future<void> settle(WidgetTester pTester) async {
    for (var vTry = 0; vTry < 30; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
    await pTester.pumpAndSettle();
  }

  testWidgets('la place prise par les données s\'affiche, fichier par fichier', (pTester) async {
    File('${vFolder.path}/maison.json').writeAsStringSync('x' * 2048);
    File('${vFolder.path}/notes.json').writeAsStringSync('{}');
    await open(pTester);
    await settle(pTester);
    for (var vTry = 0; vTry < 100 && find.text('Total : 2,0 Ko').evaluate().isEmpty; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await pTester.pump();
    }

    expect(find.text('Total : 2,0 Ko'), findsOneWidget);
    expect(find.byKey(const Key('data-size-maison.json')), findsOneWidget);
  });

  testWidgets('des données trop lourdes déclenchent le conseil de faire de la place', (
    pTester,
  ) async {
    File('${vFolder.path}/maison.json').writeAsStringSync('x' * dataSizeAlertBytes);
    await open(pTester);
    await settle(pTester);
    // La taille se lit sur le disque : on attend que l'alerte apparaisse
    for (
      var vTry = 0;
      vTry < 100 && find.byKey(const Key('data-size-alert')).evaluate().isEmpty;
      vTry++
    ) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await pTester.pump();
    }

    expect(find.byKey(const Key('data-size-alert')), findsOneWidget);
  });

  testWidgets('des données légères n\'ont pas d\'alerte', (pTester) async {
    File('${vFolder.path}/maison.json').writeAsStringSync('x' * 2048);
    await open(pTester);
    await settle(pTester);

    expect(find.byKey(const Key('data-size-alert')), findsNothing);
  });

  testWidgets('on peut ne restaurer qu\'une partie des fichiers', (pTester) async {
    vPicked = backupJson({
      'maison.json': '{"neuf":true}',
      'notes.json': '{"version":1,"notes":[]}',
    }, DateTime(2026, 11, 1));
    await open(pTester);

    await pTester.tap(find.text('Restaurer une sauvegarde'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('restore-file-notes.json')));
    await pTester.pump();
    await pTester.tap(find.widgetWithText(FilledButton, 'Restaurer'));
    await pTester.pump();
    final vTarget = File('${vFolder.path}/maison.json');
    for (var vTry = 0; vTry < 100 && !vTarget.existsSync(); vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
    await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await pTester.pumpAndSettle();

    expect(vTarget.existsSync(), isTrue);
    expect(File('${vFolder.path}/notes.json').existsSync(), isFalse);
    expect(find.text('1 fichiers restaurés.'), findsOneWidget);
  });

  testWidgets('enregistrer une sauvegarde note sa date', (pTester) async {
    await open(pTester);

    await pTester.runAsync(() async {
      await pTester.tap(find.text('Enregistrer une sauvegarde'));
      for (var vTry = 0; vTry < 100 && vSavedName == null; vTry++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      for (var vTry = 0; vTry < 100 && (await vFiles.lastBackup()) == null; vTry++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await pTester.pumpAndSettle();

    expect(await pTester.runAsync(vFiles.lastBackup), DateTime(2026, 11, 27, 21));
  });

  testWidgets('un fichier de date abîmé ne donne pas de dernière sauvegarde', (pTester) async {
    File('${vFolder.path}/derniere-sauvegarde.txt').writeAsStringSync('n importe quoi');

    expect(await pTester.runAsync(vFiles.lastBackup), isNull);
  });

  testWidgets('sans archive, pas de bouton de restauration rapide', (pTester) async {
    await open(pTester);
    await settle(pTester);

    expect(find.byKey(const Key('restore-latest')), findsNothing);
  });

  testWidgets('la dernière archive se restaure d\'un geste après confirmation', (pTester) async {
    final vArchives = Directory('${vFolder.path}/archives')..createSync();
    File(
      '${vArchives.path}/home-2026-11-01.json',
    ).writeAsStringSync(backupJson({'maison.json': '{"ancien":true}'}, DateTime(2026, 11, 1)));
    File(
      '${vArchives.path}/home-2026-11-20.json',
    ).writeAsStringSync(backupJson({'maison.json': '{"recent":true}'}, DateTime(2026, 11, 20)));
    await open(pTester);
    await settle(pTester);

    await pTester.tap(find.byKey(const Key('restore-latest')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.widgetWithText(FilledButton, 'Restaurer'));
    await pTester.pump();
    await settle(pTester);

    expect(File('${vFolder.path}/maison.json').readAsStringSync(), '{"recent":true}');
    expect(vRestoredCalls, 1);
  });

  testWidgets('la purge retire les relevés de plus d\'un an et relit les données', (pTester) async {
    File('${vFolder.path}/capteurs.json').writeAsStringSync(
      exchangeJson([
        Sensor(
          name: 'S1',
          readings: [
            Reading(at: DateTime(2025, 1, 1), temp: 19, humidity: 50),
            Reading(at: DateTime(2026, 11, 1), temp: 20, humidity: 50),
          ],
        ),
      ]),
    );
    await open(pTester);
    await settle(pTester);

    await pTester.ensureVisible(find.byKey(const Key('purge-open')));
    await pTester.tap(find.byKey(const Key('purge-open')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('purge-confirm')));
    await pTester.pump();
    await settle(pTester);

    final vLeft = parseExchange(File('${vFolder.path}/capteurs.json').readAsStringSync());
    expect(vLeft.single.readings, hasLength(1));
    expect(vRestoredCalls, 1);
    expect(find.text('1 relevé retiré.'), findsOneWidget);
    expect(File('${vFolder.path}/capteurs.json.avant').existsSync(), isTrue);
  });

  testWidgets('sans vieux relevé, la purge ne touche à rien', (pTester) async {
    File('${vFolder.path}/capteurs.json').writeAsStringSync(
      exchangeJson([
        Sensor(
          name: 'S1',
          readings: [Reading(at: DateTime(2026, 11, 1), temp: 20, humidity: 50)],
        ),
      ]),
    );
    await open(pTester);
    await settle(pTester);

    await pTester.ensureVisible(find.byKey(const Key('purge-open')));
    await pTester.tap(find.byKey(const Key('purge-open')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('purge-confirm')));
    await pTester.pump();
    await settle(pTester);

    expect(find.text('Aucun relevé à retirer.'), findsOneWidget);
    expect(vRestoredCalls, 0);
    expect(File('${vFolder.path}/capteurs.json.avant').existsSync(), isFalse);
  });

  testWidgets('une sauvegarde chiffrée demande le mot de passe puis se restaure', (pTester) async {
    vPicked = await pTester.runAsync(
      () => encryptBackup(
        backupJson({'maison.json': '{"neuf":true}'}, DateTime(2026, 11, 1)),
        'secret',
        pIterations: 1000,
      ),
    );
    await open(pTester);

    await pTester.tap(find.text('Restaurer une sauvegarde'));
    await pTester.pumpAndSettle();
    expect(find.text('Sauvegarde chiffrée'), findsOneWidget);

    await pTester.enterText(find.byKey(const Key('backup-password')), 'faux');
    await pTester.tap(find.byKey(const Key('backup-password-go')));
    await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await pTester.pumpAndSettle();

    expect(find.textContaining('Mot de passe incorrect'), findsOneWidget);
    expect(vRestoredCalls, 0);
  });

  testWidgets('une archive chiffrée demande la clé de récupération puis se restaure', (
    pTester,
  ) async {
    final vKeys = await pTester.runAsync(newArchiveKeys);
    vPicked = await pTester.runAsync(
      () => encryptArchive(
        backupJson({'maison.json': '{"neuf":true}'}, DateTime(2026, 11, 1)),
        vKeys!.publicKey,
      ),
    );
    await open(pTester);

    await pTester.tap(find.text('Restaurer une sauvegarde'));
    await pTester.pumpAndSettle();
    expect(find.text('Archive chiffrée'), findsOneWidget);

    await pTester.enterText(find.byKey(const Key('archive-recovery-key')), 'AAAA');
    await pTester.tap(find.byKey(const Key('archive-recovery-ok')));
    await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await pTester.pumpAndSettle();

    expect(find.textContaining('Clé fausse'), findsOneWidget);
    expect(vRestoredCalls, 0);

    await pTester.tap(find.text('Restaurer une sauvegarde'));
    await pTester.pumpAndSettle();
    await pTester.enterText(
      find.byKey(const Key('archive-recovery-key')),
      recoveryKeyForReading(vKeys!.recovery),
    );
    await pTester.tap(find.byKey(const Key('archive-recovery-ok')));
    await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await pTester.pumpAndSettle();
    await pTester.tap(find.widgetWithText(FilledButton, 'Restaurer'));
    await pTester.pump();
    await settle(pTester);

    expect(File('${vFolder.path}/maison.json').readAsStringSync(), '{"neuf":true}');
    expect(vRestoredCalls, 1);
  });

  testWidgets('deux mots de passe différents ne chiffrent rien', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('save-encrypted')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('backup-password')), 'un');
    await pTester.enterText(find.byKey(const Key('backup-password-again')), 'deux');
    await pTester.tap(find.byKey(const Key('backup-password-go')));
    await pTester.pumpAndSettle();

    expect(find.text('Les deux mots de passe sont différents.'), findsOneWidget);
    expect(vSavedName, isNull);
  });
}
