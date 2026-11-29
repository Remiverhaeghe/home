import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/native_action.dart';
import 'package:home/storage/native_inbox.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 18, 30);
  late Directory vFolder;
  late NativeInbox vInbox;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('home_inbox_test');
    vInbox = NativeInbox(vFolder);
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('une boîte vide ne donne rien', () async {
    expect(await vInbox.take(), isEmpty);
  });

  test('les demandes déposées sont prises dans l\'ordre, une seule fois', () async {
    await vInbox.post(NativeAction.away, vNow);
    await vInbox.post(NativeAction.back, vNow);

    expect(await vInbox.take(), [NativeAction.away, NativeAction.back]);
    expect(await vInbox.take(), isEmpty);
    expect(vFolder.listSync(), isEmpty);
  });

  test('un fichier écrit par le code natif (ligne en JSON) se lit', () async {
    File(
      '${vFolder.path}/commandes_natives.jsonl',
    ).writeAsStringSync('{"action":"away","at":"2026-12-07T18:30:00.123"}\n');

    expect(await vInbox.take(), [NativeAction.away]);
  });
}
