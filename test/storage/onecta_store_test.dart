import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta_account.dart';
import 'package:home/storage/onecta_store.dart';

void main() {
  test('fichier : absent, puis écrit et relu', () async {
    final vDir = await Directory.systemTemp.createTemp('onecta');
    addTearDown(() => vDir.delete(recursive: true));
    final vStore = FileOnectaStore(File('${vDir.path}/onecta.json'));
    expect((await vStore.load()).credentials, isNull);
    await vStore.save(
      const OnectaData(
        credentials: OnectaCredentials(clientId: 'i', clientSecret: 's'),
      ),
    );
    expect((await vStore.load()).credentials?.clientId, 'i');
    expect(File('${vDir.path}/onecta.json.tmp').existsSync(), isFalse);
  });

  test('fichier : deux enregistrements simultanés aboutissent, le dernier reste', () async {
    final vDir = await Directory.systemTemp.createTemp('onecta');
    addTearDown(() => vDir.delete(recursive: true));
    final vStore = FileOnectaStore(File('${vDir.path}/onecta.json'));
    await Future.wait([
      vStore.save(const OnectaData(pendingState: 'a')),
      vStore.save(const OnectaData(pendingState: 'b')),
      vStore.save(const OnectaData(pendingState: 'c')),
    ]);

    expect((await vStore.load()).pendingState, 'c');
    expect(File('${vDir.path}/onecta.json.tmp').existsSync(), isFalse);
  });

  test('mémoire', () async {
    final vStore = MemoryOnectaStore();
    await vStore.save(const OnectaData(pendingState: 'x'));
    expect((await vStore.load()).pendingState, 'x');
  });
}
