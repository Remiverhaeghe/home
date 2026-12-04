import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/scene_runs_store.dart';

void main() {
  late Directory vDir;

  setUp(() => vDir = Directory.systemTemp.createTempSync('scenes'));
  tearDown(() => vDir.deleteSync(recursive: true));

  test('les exécutions se relisent ; sans fichier ou fichier abîmé, la liste est vide', () async {
    final vFile = File('${vDir.path}/scenes-heure.json');
    final vStore = FileSceneRunsStore(vFile);

    expect(await vStore.load(), isEmpty);
    await vStore.save({'Salon|matin': '2026-12-07'});
    expect(await vStore.load(), {'Salon|matin': '2026-12-07'});

    await vFile.writeAsString('pas du json');
    expect(await vStore.load(), isEmpty);
    await vFile.writeAsString('[1, 2]');
    expect(await vStore.load(), isEmpty);
    await vFile.writeAsString('{"a": "2026-12-07", "b": 3}');
    expect(await vStore.load(), {'a': '2026-12-07'});
  });

  test('le magasin en mémoire garde une copie', () async {
    final vStore = MemorySceneRunsStore();
    final vRuns = {'a': 'x'};
    await vStore.save(vRuns);
    vRuns['b'] = 'y';

    expect(await vStore.load(), {'a': 'x'});
  });
}
