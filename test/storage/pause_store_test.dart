import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/pause_store.dart';

void main() {
  late Directory vDir;

  setUp(() => vDir = Directory.systemTemp.createTempSync('pause'));
  tearDown(() => vDir.deleteSync(recursive: true));

  test('la fin de pause s\'écrit, se relit et s\'efface', () async {
    final vStore = FilePauseStore(vDir);
    final vUntil = DateTime(2026, 12, 8, 6);

    expect(await vStore.load(), isNull);
    await vStore.save(vUntil);
    expect(await vStore.load(), vUntil);
    await vStore.save(null);
    expect(await vStore.load(), isNull);
    expect(File('${vDir.path}/pause-plan.json').existsSync(), isFalse);
  });

  test('effacer une pause qui n\'existe pas ne plante pas', () async {
    await FilePauseStore(vDir).save(null);
  });
}
