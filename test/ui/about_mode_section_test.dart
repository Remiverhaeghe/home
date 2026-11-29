import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/home_mode.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/ui/about_mode_section.dart';

import '../support/localized.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_mode'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  testWidgets('choisir « Relais » est gardé et noté dans le journal', (pTester) async {
    final vFiles = BackgroundFiles(vFolder);
    final vDetail = MemoryDetailLog(on: true);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: AboutModeSection(files: vFiles, detail: vDetail),
        ),
      ),
    );
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
    expect(find.textContaining('Le téléphone de tous les jours'), findsOneWidget);

    await pTester.tap(find.text('Relais'));
    for (
      var vTry = 0;
      vTry < 150 && find.textContaining('pas encore disponible').evaluate().isEmpty;
      vTry++
    ) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }

    expect(find.textContaining('pas encore disponible'), findsOneWidget);
    expect(vDetail.text, contains('[mode] rôle de l\'appareil : relay'));
    expect(await pTester.runAsync(vFiles.homeMode), HomeMode.relay);
  });
}
