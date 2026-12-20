import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/runners/quota_runner.dart';
import 'package:home/logic/onecta_account.dart';
import 'package:home/storage/onecta_store.dart';

import '../support/fake_background.dart';

void main() {
  final vNow = DateTime.utc(2026, 12, 11, 10);
  late Directory vFolder;
  late FakeAlertNotifier vNotifier;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_quota_test');
    vNotifier = FakeAlertNotifier();
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> spent(int pUsed) => FileOnectaStore(File('${vFolder.path}/onecta.json')).save(
    OnectaData(
      budget: OnectaBudget(day: OnectaBudget.dayKey(vNow), used: pUsed),
    ),
  );

  Future<bool> run() => sendQuotaAlertIfDue(pFolder: vFolder, pNow: vNow, pNotifier: vNotifier);

  test('sous le seuil ou sans compte, rien ne part', () async {
    expect(await run(), isFalse);
    await spent(100);
    expect(await run(), isFalse);
    expect(vNotifier.summaries, isEmpty);
  });

  test('au seuil, l\'avis part une seule fois dans la journée', () async {
    await spent(155);

    expect(await run(), isTrue);
    expect(await run(), isFalse);
    expect(vNotifier.summaries, hasLength(1));
  });

  test('le lendemain, l\'avis peut repartir', () async {
    await spent(155);
    await run();
    File('${vFolder.path}/quota-prevenu.txt').writeAsStringSync('2026-12-10');

    expect(await run(), isTrue);
  });

  test('juste avant l\'arrêt des commandes, un second avis part, puis plus rien', () async {
    await spent(155);
    expect(await run(), isTrue);
    await spent(191);

    expect(await run(), isTrue);
    expect(await run(), isFalse);
    expect(vNotifier.summaries, hasLength(2));
    expect(vNotifier.summaries.last, contains('Plus que 4 requêtes'));
  });

  test(
    'un avis déjà donné à l\'approche ne repart pas tant que le second seuil n\'est pas là',
    () async {
      File('${vFolder.path}/quota-prevenu.txt').writeAsStringSync('2026-12-11');
      await spent(160);

      expect(await run(), isFalse);
    },
  );

  test('d\'emblée au second seuil, un seul avis part', () async {
    await spent(192);

    expect(await run(), isTrue);
    expect(await run(), isFalse);
    expect(vNotifier.summaries, hasLength(1));
  });
}
