import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ble/tp357_link.dart';
import 'package:home/logic/pending_readings.dart';
import 'package:home/logic/tp357.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/ui/range_test_section.dart';

import '../support/localized.dart';

/// Liaison de test : un capteur répond, l'autre jamais.
class _SelectiveLink implements Tp357Link {
  @override
  Stream<TempHumidity> live(String pDeviceId) => pDeviceId == 'proche'
      ? Stream.value((temp: 20.0, humidity: 50.0))
      : const Stream<TempHumidity>.empty();

  @override
  Stream<Tp357Device> scan() => const Stream.empty();

  @override
  Stream<List<int>> rawHistory(String pDeviceId, HistoryPeriod pPeriod) => const Stream.empty();

  @override
  Stream<String> probeProtocol(String pDeviceId) => const Stream.empty();

  @override
  Stream<String> probeHistory(String pDeviceId, DateTime pNow, List<int> pWindows) =>
      const Stream.empty();

  @override
  Future<void> reset() async {}
}

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_range'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  testWidgets('le test dit quel capteur répond et lequel est trop loin', (pTester) async {
    final vFiles = BackgroundFiles(vFolder);
    await pTester.runAsync(
      () => vFiles.saveFollowed(const [
        FollowedDevice(id: 'proche', name: 'Salon'),
        FollowedDevice(id: 'loin', name: 'Cave'),
      ]),
    );
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: RangeTestSection(
            files: vFiles,
            link: _SelectiveLink(),
            wait: const Duration(milliseconds: 50),
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('range-test')));
    for (var vTry = 0; vTry < 20 && find.textContaining('Cave').evaluate().isEmpty; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await pTester.pump();
    }

    expect(find.textContaining('Salon : mesure reçue en'), findsOneWidget);
    expect(find.textContaining('Cave : aucune mesure'), findsOneWidget);
  });
}
