import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/chantier_shopping.dart';
import 'package:home/storage/course_list_store.dart';

void main() {
  test('les courses écrites se relisent, sans fichier temporaire laissé', () async {
    final vFolder = Directory.systemTemp.createTempSync('courses');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vStore = FileCourseListStore(File('${vFolder.path}/courses-chantier.json'));

    expect(await vStore.load(), isEmpty);

    await vStore.save([
      const CourseLine(id: 'a', room: 'Salon', label: 'A', quantity: 3, unitPrice: 4, done: true),
    ]);
    final vBack = await vStore.load();

    expect(vBack.single.done, isTrue);
    expect(vBack.single.total, 12);
    expect(File('${vFolder.path}/courses-chantier.json.tmp').existsSync(), isFalse);
  });

  test('la mémoire sert aux tests des autres écrans', () async {
    final vStore = MemoryCourseListStore();
    await vStore.save(const [CourseLine(id: 'a', room: 'Salon', label: 'A', quantity: 1)]);

    expect((await vStore.load()).length, 1);
  });
}
