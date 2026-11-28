import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/read_health.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/storage/error_log_store.dart';
import 'package:home/ui/about_report_section.dart';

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
}
