import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/storage/file_sensor_store.dart';
import 'package:home/storage/quarantine.dart';

import '../support/sensors.dart';

void main() {
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_test'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  test('sans fichier, aucun capteur', () async {
    final vStore = FileSensorStore(File('${vFolder.path}/capteurs.json'));

    expect(await vStore.load(), isEmpty);
  });

  test('ce qui est enregistré se relit, sans fichier temporaire laissé', () async {
    final vFile = File('${vFolder.path}/capteurs.json');
    final vStore = FileSensorStore(vFile);

    await vStore.save([bathroomSensor()]);
    final vBack = await vStore.load();

    expect(vBack.single.name, 'Salle de bain');
    expect(vBack.single.readings, hasLength(3));
    expect(File('${vFile.path}.tmp').existsSync(), isFalse);
  });

  test('un fichier abîmé est ignoré au lieu de bloquer l\'appli', () async {
    final vFile = File('${vFolder.path}/capteurs.json')..writeAsStringSync('{ pas du json');

    expect(await FileSensorStore(vFile).load(), isEmpty);
  });

  test(
    'un fichier abîmé est mis de côté, pour que l\'écriture suivante ne l\'efface pas',
    () async {
      final vFile = File('${vFolder.path}/capteurs.json')..writeAsStringSync('{ pas du json');
      final vStore = FileSensorStore(vFile);

      await vStore.load();
      await vStore.save([bathroomSensor()]);

      expect(File('${vFile.path}.abime').readAsStringSync(), '{ pas du json');
      expect((await vStore.load()).single.name, 'Salle de bain');
      expect(await quarantinedNames(vFolder), ['capteurs.json.abime']);
    },
  );

  test('une copie plus ancienne est remplacée, et effacer la mise de côté la retire', () async {
    final vFile = File('${vFolder.path}/capteurs.json');
    File('${vFile.path}.abime').writeAsStringSync('ancien');
    vFile.writeAsStringSync('abîmé');

    expect(await quarantine(vFile), isNotNull);

    expect(File('${vFile.path}.abime').readAsStringSync(), 'abîmé');
    expect(vFile.existsSync(), isFalse);
    expect(await clearQuarantine(vFolder), 1);
    expect(await quarantinedNames(vFolder), isEmpty);
  });

  test('mettre de côté un fichier absent ne plante pas', () async {
    expect(await quarantine(File('${vFolder.path}/rien.json')), isNull);
  });
}
