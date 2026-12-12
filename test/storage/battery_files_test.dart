import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/tp357.dart';
import 'package:home/storage/background_files.dart';

void main() {
  late Directory vFolder;
  late BackgroundFiles vFiles;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_battery');
    vFiles = BackgroundFiles(vFolder);
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('sans fichier, aucun palier', () async {
    expect(await vFiles.loadBatteries(), isEmpty);
  });

  test('un palier noté se relit, un même palier de moins d\'une heure ne réécrit pas', () async {
    await vFiles.noteBattery('TP357S (D455)', Tp357Battery.full, DateTime(2026, 12, 12, 23));
    await vFiles.noteBattery('TP357S (D455)', Tp357Battery.full, DateTime(2026, 12, 12, 23, 30));

    final vNotes = await vFiles.loadBatteries();

    expect(vNotes['TP357S (D455)']!.level, Tp357Battery.full);
    expect(vNotes['TP357S (D455)']!.at, DateTime(2026, 12, 12, 23));
  });

  test('un palier qui change est noté tout de suite', () async {
    await vFiles.noteBattery('TP357S (D455)', Tp357Battery.full, DateTime(2026, 12, 12, 23));
    await vFiles.noteBattery('TP357S (D455)', Tp357Battery.low, DateTime(2026, 12, 12, 23, 5));

    expect((await vFiles.loadBatteries())['TP357S (D455)']!.level, Tp357Battery.low);
  });
}
