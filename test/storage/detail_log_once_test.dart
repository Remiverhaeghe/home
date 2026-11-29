import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/detail_log.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('detail_once'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  test(
    'le journal s\'active à la première fois, puis le choix de l\'utilisateur est respecté',
    () async {
      final vLog = FileDetailLog(vFolder);

      await vLog.enableOnce();
      expect(await vLog.isOn(), isTrue);

      await vLog.setOn(pOn: false);
      await vLog.enableOnce();
      expect(await vLog.isOn(), isFalse);
    },
  );

  test('une note n\'est écrite que si le journal est actif', () async {
    final vLog = FileDetailLog(vFolder);

    await vLog.note('service', 'avant activation');
    await vLog.enableOnce();
    await vLog.note('service', 'après activation');

    final vText = await vLog.read();
    expect(vText, contains('après activation'));
    expect(vText, isNot(contains('avant activation')));
  });
}
