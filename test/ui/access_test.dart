import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/state/access_controls.dart';
import 'package:home/storage/lock_store.dart';
import 'package:home/ui/about_access_section.dart';
import 'package:home/ui/lock_screen.dart';

import '../support/localized.dart';

void main() {
  var vNow = DateTime(2026, 11, 29, 12);
  late AppLockController vLock;
  late ReadOnlyController vReadOnly;

  setUp(() async {
    vNow = DateTime(2026, 11, 29, 12);
    vLock = AppLockController(MemoryLockStore(), clock: () => vNow);
    vReadOnly = ReadOnlyController(MemoryReadOnlyStore());
  });

  group('écran de code', () {
    Future<void> open(WidgetTester pTester) async {
      await vLock.setPin('2468');
      vLock.lockNow();
      await pTester.pumpWidget(localized(LockScreen(controller: vLock)));
    }

    testWidgets('un mauvais code est signalé, le bon déverrouille', (pTester) async {
      await open(pTester);

      await pTester.enterText(find.byKey(const Key('lock-pin')), '0000');
      await pTester.tap(find.byKey(const Key('lock-unlock')));
      await pTester.pump();
      expect(find.text('Code incorrect.'), findsOneWidget);
      expect(vLock.locked, isTrue);

      await pTester.enterText(find.byKey(const Key('lock-pin')), '2468');
      await pTester.tap(find.byKey(const Key('lock-unlock')));
      await pTester.pump();
      expect(vLock.locked, isFalse);
    });

    testWidgets('après trois échecs, l\'attente est annoncée', (pTester) async {
      await open(pTester);

      for (var vTry = 0; vTry < 3; vTry++) {
        await pTester.enterText(find.byKey(const Key('lock-pin')), '0000');
        await pTester.tap(find.byKey(const Key('lock-unlock')));
        await pTester.pump();
      }

      expect(find.textContaining('Réessaie dans 30 s'), findsOneWidget);
    });
  });

  group('section Accès', () {
    Future<void> open(WidgetTester pTester) async {
      await pTester.pumpWidget(
        localized(
          Scaffold(
            body: SingleChildScrollView(
              child: AboutAccessSection(
                access: AccessControls(lock: vLock, readOnly: vReadOnly),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('un code trop court est refusé, un bon code est enregistré', (pTester) async {
      await open(pTester);

      await pTester.enterText(find.byKey(const Key('access-pin')), '12');
      await pTester.tap(find.byKey(const Key('access-pin-set')));
      await pTester.pump();
      expect(find.text('Le code doit avoir de 4 à 8 chiffres.'), findsOneWidget);
      expect(vLock.enabled, isFalse);

      await pTester.enterText(find.byKey(const Key('access-pin')), '2468');
      await pTester.tap(find.byKey(const Key('access-pin-set')));
      await pTester.pump();
      expect(vLock.enabled, isTrue);
      expect(find.text('Code enregistré.'), findsOneWidget);
    });

    testWidgets('retirer le code demande le bon, et on peut verrouiller à la main', (
      pTester,
    ) async {
      await vLock.setPin('2468');
      await open(pTester);

      await pTester.enterText(find.byKey(const Key('access-pin')), '1111');
      await pTester.tap(find.byKey(const Key('access-pin-remove')));
      await pTester.pump();
      expect(find.text('Code incorrect.'), findsOneWidget);
      expect(vLock.enabled, isTrue);

      await pTester.tap(find.byKey(const Key('access-lock-now')));
      await pTester.pump();
      expect(vLock.locked, isTrue);

      await vLock.unlock('2468');
      await pTester.pump();
      await pTester.enterText(find.byKey(const Key('access-pin')), '2468');
      await pTester.tap(find.byKey(const Key('access-pin-remove')));
      await pTester.pump();
      expect(vLock.enabled, isFalse);
      expect(find.text('Code retiré.'), findsOneWidget);
    });

    testWidgets('l\'interrupteur règle la lecture seule', (pTester) async {
      await open(pTester);

      await pTester.tap(find.byKey(const Key('access-read-only')));
      await pTester.pump();

      expect(vReadOnly.on, isTrue);
    });

    testWidgets('avec un code, quitter la lecture seule le demande', (pTester) async {
      await open(pTester);
      await vLock.setPin('2468');
      await vLock.unlock('2468');
      await vReadOnly.set(pOn: true);
      await pTester.pump();

      await pTester.tap(find.byKey(const Key('access-read-only')));
      await pTester.pump();
      expect(vReadOnly.on, isTrue);
      expect(find.textContaining('tape ton code'), findsOneWidget);

      await pTester.enterText(find.byKey(const Key('access-pin')), '2468');
      await pTester.tap(find.byKey(const Key('access-read-only')));
      await pTester.pump();
      expect(vReadOnly.on, isFalse);
    });

    testWidgets('sans code, la lecture seule se quitte librement', (pTester) async {
      await open(pTester);
      await vReadOnly.set(pOn: true);
      await pTester.pump();

      await pTester.tap(find.byKey(const Key('access-read-only')));
      await pTester.pump();

      expect(vReadOnly.on, isFalse);
    });
  });
}
