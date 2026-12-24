import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/read_health.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/logic/pc_bridge.dart';
import 'package:home/storage/error_log_store.dart';
import 'package:home/storage/pc_bridge_store.dart';
import 'package:home/ui/about_report_section.dart';

import '../support/fake_pc_link.dart';
import '../support/localized.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_report'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  testWidgets('le bouton enregistre un rapport avec la santé du relevé et le journal', (
    pTester,
  ) async {
    final vFiles = BackgroundFiles(vFolder);
    await pTester.runAsync(
      () => vFiles.saveHealth(
        const ReadHealth().record('Salon', DateTime(2026, 12, 7, 9), pOk: true),
      ),
    );
    final vDetail = MemoryDetailLog()..text = 'tour début';
    String? vName;
    String? vText;
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: AboutReportSection(
            files: vFiles,
            log: MemoryErrorLogStore(),
            detail: vDetail,
            clock: () => DateTime(2026, 12, 7, 14),
            saveFile: (pName, Uint8List pBytes) async {
              vName = pName;
              vText = utf8.decode(pBytes);

              return true;
            },
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('report-save')));
    for (var vTry = 0; vTry < 20 && vText == null; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await pTester.pump();
    }

    expect(vName, 'home-rapport.txt');
    expect(vText, contains('Salon : dernier relevé 2026-12-07 09:00'));
    expect(vText, contains('tour début'));
    expect(find.text('Rapport enregistré.'), findsOneWidget);
  });

  testWidgets('Envoyer au PC dépose le rapport sous un nom daté, et dit si le PC refuse', (
    pTester,
  ) async {
    final vLink = FakePcLink();
    final vStore = MemoryPcBridgeStore(
      const PcBridge(host: '192.168.1.20', port: 8765, token: 'abcdefgh'),
    );
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: AboutReportSection(
            files: BackgroundFiles(vFolder),
            log: MemoryErrorLogStore(),
            detail: MemoryDetailLog()..text = 'tour début',
            bridge: vStore,
            link: vLink,
            clock: () => DateTime(2026, 12, 7, 14, 5, 9),
            saveFile: (_, _) async => true,
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('report-send-pc')));
    for (var vTry = 0; vTry < 20 && vLink.sent.isEmpty; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await pTester.pump();
    }

    expect(vLink.sent.single.$2, 'home-rapport-20261207-140509.txt');
    expect(utf8.decode(vLink.sent.single.$3), contains('tour début'));
    expect(find.text('Rapport déposé sur le PC.'), findsOneWidget);

    // Un message en attente cache le suivant : on efface le premier avant le second envoi
    ScaffoldMessenger.of(pTester.element(find.byType(Scaffold))).clearSnackBars();
    await pTester.pump(const Duration(seconds: 1));
    vLink.failWith = 'jeton refusé par le récepteur';
    await pTester.tap(find.byKey(const Key('report-send-pc')));
    for (var vTry = 0; vTry < 20; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await pTester.pump();
    }
    expect(find.text('Dépôt impossible : jeton refusé par le récepteur.'), findsOneWidget);
  });

  testWidgets('une panne imprévue du dépôt est dite à l\'écran, jamais avalée', (pTester) async {
    final vLink = FakePcLink()..crashWith = const FormatException('x');
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: AboutReportSection(
            files: BackgroundFiles(vFolder),
            log: MemoryErrorLogStore(),
            detail: MemoryDetailLog(),
            bridge: MemoryPcBridgeStore(
              const PcBridge(host: '192.168.1.20', port: 8765, token: 'abcdefgh'),
            ),
            link: vLink,
            clock: () => DateTime(2026, 12, 7, 14),
            saveFile: (_, _) async => true,
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('report-send-pc')));
    for (var vTry = 0; vTry < 20; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await pTester.pump();
    }

    expect(find.text('Dépôt impossible : erreur imprévue (FormatException).'), findsOneWidget);
  });

  testWidgets('sans réglage, Envoyer au PC demande l\'adresse, le port et le jeton', (
    pTester,
  ) async {
    final vLink = FakePcLink();
    final vStore = MemoryPcBridgeStore();
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: AboutReportSection(
            files: BackgroundFiles(vFolder),
            log: MemoryErrorLogStore(),
            bridge: vStore,
            link: vLink,
            clock: () => DateTime(2026, 12, 7, 14),
            saveFile: (_, _) async => true,
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('report-send-pc')));
    await pTester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('pc-host')), findsOneWidget);

    await pTester.enterText(find.byKey(const Key('pc-host')), '8.8.8.8');
    await pTester.pump();
    expect(find.byKey(const Key('pc-invalid')), findsOneWidget);
    expect(pTester.widget<FilledButton>(find.byKey(const Key('pc-save'))).onPressed, isNull);

    await pTester.enterText(find.byKey(const Key('pc-host')), '192.168.1.20');
    await pTester.enterText(find.byKey(const Key('pc-token')), 'abcdefgh');
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('pc-nightly')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('pc-save')));
    for (var vTry = 0; vTry < 20 && vLink.sent.isEmpty; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await pTester.pump();
    }

    expect(vStore.saved.host, '192.168.1.20');
    expect(vStore.saved.nightly, isTrue);
    expect(vLink.sent, hasLength(1));
  });

  testWidgets('Tout envoyer dépose le rapport, la sauvegarde et les journaux présents', (
    pTester,
  ) async {
    File('${vFolder.path}/journal-erreurs.txt').writeAsStringSync('boom');
    File('${vFolder.path}/notes.json').writeAsStringSync('{}');
    File('${vFolder.path}/pont-pc.json').writeAsStringSync('{"token":"secretsecret"}');
    final vLink = FakePcLink();
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: AboutReportSection(
            files: BackgroundFiles(vFolder),
            log: MemoryErrorLogStore(),
            detail: MemoryDetailLog()..text = 'tour début',
            bridge: MemoryPcBridgeStore(
              const PcBridge(host: '192.168.1.20', port: 8765, token: 'abcdefgh'),
            ),
            link: vLink,
            clock: () => DateTime(2026, 12, 7, 14, 5, 9),
            saveFile: (_, _) async => true,
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('report-send-all-pc')));
    // Une quarantaine de lectures de fichiers à la suite : chacune demande un tour de boucle
    for (var vTry = 0; vTry < 400 && vLink.sent.length < 3; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await pTester.pump();
    }

    final vNames = vLink.sent.map((pSent) => pSent.$2).toList();
    expect(vNames, contains('home-rapport-20261207-140509.txt'));
    expect(vNames, contains('home-sauvegarde-20261207.json'));
    expect(vNames, contains('journal-erreurs-20261207.txt'));
    expect(vLink.sent.any((pSent) => utf8.decode(pSent.$3).contains('secretsecret')), isFalse);
    expect(find.text('${vNames.length} fichiers déposés sur le PC.'), findsOneWidget);
  });
}
