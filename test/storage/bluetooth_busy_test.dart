import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/background_files.dart';

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;
  final vNow = DateTime(2026, 12, 12, 20);

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_bt_busy');
    vFiles = BackgroundFiles(vFolder);
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('sans marque, le Bluetooth est libre', () async {
    expect(await vFiles.bluetoothBusy(vNow), isFalse);
  });

  test('la marque rend le Bluetooth occupé, puis le retrait le libère', () async {
    await vFiles.markBluetoothBusy(vNow);

    expect(await vFiles.bluetoothBusy(vNow.add(const Duration(seconds: 20))), isTrue);
    expect(await vFiles.bluetoothBusy(vNow.add(const Duration(minutes: 5))), isFalse);

    await vFiles.clearBluetoothBusy();
    expect(await vFiles.bluetoothBusy(vNow), isFalse);
    await vFiles.clearBluetoothBusy();
  });

  test('deux retraits en même temps ne font pas d\'erreur', () async {
    await vFiles.markBluetoothBusy(vNow);

    await Future.wait([vFiles.clearBluetoothBusy(), vFiles.clearBluetoothBusy()]);

    expect(await vFiles.bluetoothBusy(vNow), isFalse);
  });

  test('une marque illisible ne bloque pas', () async {
    File('${vFolder.path}/bluetooth-occupe.txt').writeAsStringSync('n importe quoi');

    expect(await vFiles.bluetoothBusy(vNow), isFalse);
  });
}
