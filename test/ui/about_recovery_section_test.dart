import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/about_recovery_section.dart';

import '../support/localized.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_recovery'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> settle(WidgetTester pTester) async {
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await pTester.pump();
    }
  }

  Future<void> open(WidgetTester pTester) async {
    await pTester.pumpWidget(
      localized(Scaffold(body: AboutRecoverySection(files: BackgroundFiles(vFolder)))),
    );
    await settle(pTester);
  }

  testWidgets('sans fichier mis de côté, la section n\'apparaît pas', (pTester) async {
    await open(pTester);

    expect(find.byKey(const Key('recovery-clear')), findsNothing);
  });

  testWidgets('un fichier mis de côté est listé, puis effacé', (pTester) async {
    File('${vFolder.path}/capteurs.json.abime').writeAsStringSync('x');
    await open(pTester);

    expect(find.byKey(const Key('recovery-capteurs.json.abime')), findsOneWidget);

    await pTester.tap(find.byKey(const Key('recovery-clear')));
    await settle(pTester);

    expect(find.byKey(const Key('recovery-clear')), findsNothing);
    expect(File('${vFolder.path}/capteurs.json.abime').existsSync(), isFalse);
  });
}
