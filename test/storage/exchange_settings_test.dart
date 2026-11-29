import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/exchange_folder.dart';
import 'package:home/storage/background_files.dart';

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_exchange_settings');
    vFiles = BackgroundFiles(vFolder);
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('aucun dossier au départ, puis celui qu\'on choisit, puis plus rien', () async {
    expect(await vFiles.exchangeFolder(), isNull);

    await vFiles.setExchangeFolder('  /storage/emulated/0/Sync/Home  ');
    expect(await vFiles.exchangeFolder(), '/storage/emulated/0/Sync/Home');

    await vFiles.setExchangeFolder(null);
    expect(await vFiles.exchangeFolder(), isNull);
    await vFiles.setExchangeFolder(null);
    expect(await vFiles.exchangeFolder(), isNull);
  });

  test('un dossier vide vaut aucun dossier', () async {
    await vFiles.setExchangeFolder('/a');

    await vFiles.setExchangeFolder('   ');

    expect(await vFiles.exchangeFolder(), isNull);
  });

  test('l\'identifiant de l\'appareil est tiré une fois et ne change plus', () async {
    final vFirst = await vFiles.deviceTag(Random(3));
    final vSecond = await vFiles.deviceTag(Random(99));

    expect(vFirst, matches(RegExp(r'^[0-9a-f]{6}$')));
    expect(vSecond, vFirst);
  });

  test('un identifiant abîmé est remplacé par un bon', () async {
    File('${vFolder.path}/echange-appareil.txt').writeAsStringSync('../../x');

    final vTag = await vFiles.deviceTag(Random(3));

    expect(exchangeTagOf(exchangeFileFor(vTag)), vTag);
  });

  test('la lecture des autres appareils est éteinte au départ', () async {
    expect(await vFiles.exchangeReadEnabled(), isFalse);

    await vFiles.setExchangeReadEnabled(pOn: true);
    expect(await vFiles.exchangeReadEnabled(), isTrue);

    await vFiles.setExchangeReadEnabled(pOn: false);
    expect(await vFiles.exchangeReadEnabled(), isFalse);
  });

  test('la date de la dernière alerte vue se retient', () async {
    expect(await vFiles.exchangeAlertsSeen(), isNull);

    await vFiles.setExchangeAlertsSeen(DateTime(2026, 11, 29, 10, 30));

    expect(await vFiles.exchangeAlertsSeen(), DateTime(2026, 11, 29, 10, 30));
  });

  test('l\'état du dépôt et de la lecture se relit, y compris un problème', () async {
    expect((await vFiles.exchangeState()).lastPublish, isNull);

    await vFiles.saveExchangeState(
      ExchangeState(
        lastPublish: DateTime(2026, 11, 29, 12),
        lastRead: DateTime(2026, 11, 29, 12, 5),
        lastRelayReading: DateTime(2026, 11, 29, 11, 58),
        lastError: 'accès refusé',
      ),
    );

    final vState = await vFiles.exchangeState();
    expect(vState.lastPublish, DateTime(2026, 11, 29, 12));
    expect(vState.lastRead, DateTime(2026, 11, 29, 12, 5));
    expect(vState.lastRelayReading, DateTime(2026, 11, 29, 11, 58));
    expect(vState.lastError, 'accès refusé');
  });

  test('un fichier d\'état abîmé donne un état vide', () async {
    File('${vFolder.path}/echange-etat.json').writeAsStringSync('pas du json');

    expect((await vFiles.exchangeState()).lastPublish, isNull);
  });
}
