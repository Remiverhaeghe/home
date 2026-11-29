import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/exchange_folder.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/ui/about_exchange_section.dart';

import '../support/localized.dart';

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;
  final vNow = DateTime(2026, 11, 29, 12);

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_exchange_ui');
    vFiles = BackgroundFiles(vFolder);
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> settle(WidgetTester pTester, [bool Function()? pDone]) async {
    for (var vTry = 0; vTry < 30 && !(pDone?.call() ?? false); vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  Future<void> show(
    WidgetTester pTester, {
    String? pPicked,
    bool pAccess = true,
    MemoryDetailLog? pDetail,
    List<bool>? pAsked,
  }) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: AboutExchangeSection(
              files: vFiles,
              detail: pDetail,
              pickFolder: () async => pPicked,
              hasAccess: () async => pAccess,
              askAccess: () async {
                pAsked?.add(true);

                return true;
              },
              clock: () => vNow,
            ),
          ),
        ),
      ),
    );
    await settle(pTester, () => find.byKey(const Key('exchange-folder')).evaluate().isNotEmpty);
  }

  testWidgets('sans dossier, seul le choix du dossier est proposé', (pTester) async {
    await show(pTester);

    expect(find.text('Aucun dossier choisi.'), findsOneWidget);
    expect(find.byKey(const Key('exchange-pick')), findsOneWidget);
    expect(find.byKey(const Key('exchange-remove')), findsNothing);
    expect(find.byKey(const Key('exchange-read')), findsNothing);
  });

  testWidgets('choisir un dossier le garde et le note, sans afficher d\'adresse dans le journal', (
    pTester,
  ) async {
    final vDetail = MemoryDetailLog(on: true);
    await show(pTester, pPicked: '/storage/emulated/0/Sync/Home', pDetail: vDetail);

    await pTester.tap(find.byKey(const Key('exchange-pick')));
    await settle(pTester, () => find.byKey(const Key('exchange-remove')).evaluate().isNotEmpty);

    expect(find.text('Dossier : /storage/emulated/0/Sync/Home'), findsOneWidget);
    expect(await pTester.runAsync(vFiles.exchangeFolder), '/storage/emulated/0/Sync/Home');
    expect(vDetail.text, contains('[echange] dossier d\'échange choisi'));
    expect(vDetail.text, isNot(contains('Sync/Home')));
  });

  testWidgets('annuler le sélecteur ne change rien', (pTester) async {
    await show(pTester);

    await pTester.tap(find.byKey(const Key('exchange-pick')));
    await settle(pTester);

    expect(await pTester.runAsync(vFiles.exchangeFolder), isNull);
  });

  testWidgets('retirer le dossier le défait', (pTester) async {
    await pTester.runAsync(() => vFiles.setExchangeFolder('/a'));
    await show(pTester);

    await pTester.tap(find.byKey(const Key('exchange-remove')));
    await settle(pTester, () => find.text('Aucun dossier choisi.').evaluate().isNotEmpty);

    expect(find.text('Aucun dossier choisi.'), findsOneWidget);
    expect(await pTester.runAsync(vFiles.exchangeFolder), isNull);
  });

  testWidgets('sans accès aux fichiers, le bouton d\'accès apparaît', (pTester) async {
    await pTester.runAsync(() => vFiles.setExchangeFolder('/a'));
    final vAsked = <bool>[];
    await show(pTester, pAccess: false, pAsked: vAsked);

    expect(find.byKey(const Key('exchange-access')), findsOneWidget);
    await pTester.tap(find.byKey(const Key('exchange-access')));
    await settle(pTester, () => vAsked.isNotEmpty);

    expect(vAsked, [true]);
  });

  testWidgets('avec l\'accès, pas de bouton d\'accès', (pTester) async {
    await pTester.runAsync(() => vFiles.setExchangeFolder('/a'));
    await show(pTester);

    expect(find.byKey(const Key('exchange-access')), findsNothing);
  });

  testWidgets('l\'interrupteur de lecture se retient', (pTester) async {
    await pTester.runAsync(() => vFiles.setExchangeFolder('/a'));
    await show(pTester);

    await pTester.tap(find.byKey(const Key('exchange-read')));
    await settle(pTester);
    await settle(pTester);

    expect(await pTester.runAsync(vFiles.exchangeReadEnabled), isTrue);
  });

  testWidgets('le dernier dépôt, la dernière lecture, le relevé du relais et le problème', (
    pTester,
  ) async {
    await pTester.runAsync(() => vFiles.setExchangeFolder('/a'));
    await pTester.runAsync(
      () => vFiles.saveExchangeState(
        ExchangeState(
          lastPublish: vNow.subtract(const Duration(minutes: 7)),
          lastRead: vNow.subtract(const Duration(hours: 5)),
          lastRelayReading: vNow.subtract(const Duration(minutes: 12)),
          lastError: 'accès refusé par Android (code 13)',
        ),
      ),
    );
    await show(pTester);

    expect(find.text('Dernier dépôt : il y a 7 min'), findsOneWidget);
    expect(find.text('Dernière lecture : il y a 5 h'), findsOneWidget);
    expect(find.text('Dernier relevé reçu du relais : il y a 12 min'), findsOneWidget);
    expect(find.textContaining('accès refusé par Android'), findsOneWidget);
  });

  testWidgets('sans dépôt ni lecture, « jamais » et pas de relevé du relais', (pTester) async {
    await pTester.runAsync(() => vFiles.setExchangeFolder('/a'));
    await show(pTester);

    expect(find.text('Dernier dépôt : jamais'), findsOneWidget);
    expect(find.text('Dernière lecture : jamais'), findsOneWidget);
    expect(find.byKey(const Key('exchange-relay-reading')), findsNothing);
    expect(find.byKey(const Key('exchange-error')), findsNothing);
  });
}
