import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/widget_writer.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/reading.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/file_sensor_store.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/storage/house_store.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 8, 30);
  late Directory vFolder;

  setUp(() => vFolder = Directory.systemTemp.createTempSync('home_widget_test'));
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<void> seed(Map<String, double> pTemps) async {
    await FileSensorStore(File('${vFolder.path}/capteurs.json')).save([
      for (final vEntry in pTemps.entries)
        Sensor(
          name: vEntry.key,
          readings: [Reading(at: vNow, temp: vEntry.value, humidity: 48.4)],
        ),
    ]);
    await FileHouseStore(File('${vFolder.path}/maison.json')).save(
      House(places: {for (final vName in pTemps.keys) vName: SensorPlace(room: vName, floor: 0)}),
    );
  }

  test('sans pièce qui a un relevé, aucun fichier n\'est écrit', () async {
    expect(await writeHomeWidget(pFolder: vFolder, pNow: vNow), isFalse);
    expect(File('${vFolder.path}/widget.json').existsSync(), isFalse);
  });

  test('le fichier du widget donne les pièces par ordre alphabétique', () async {
    await seed({'Salon': 20.46, 'Cave': 12, 'Bureau': 19, 'Chambre': 17.5, 'Atelier': 15});

    expect(await writeHomeWidget(pFolder: vFolder, pNow: vNow), isTrue);
    final vJson = jsonDecode(File('${vFolder.path}/widget.json').readAsStringSync()) as Map;
    final vRooms = vJson['pieces'] as List;

    expect(vRooms.map((pRoom) => (pRoom as Map)['nom']), [
      'Atelier',
      'Bureau',
      'Cave',
      'Chambre',
      'Salon',
    ]);
    expect((vRooms.first as Map)['temp'], 15.0);
    expect((vRooms.first as Map)['hum'], 48);
    expect(vJson['at'], vNow.toIso8601String());
  });

  test('les pièces choisies par l\'utilisateur passent avant', () async {
    await seed({'Salon': 20, 'Cave': 12, 'Bureau': 19});
    await BackgroundFiles(vFolder).setWidgetRooms(['Cave']);

    await writeHomeWidget(pFolder: vFolder, pNow: vNow);
    final vJson = jsonDecode(File('${vFolder.path}/widget.json').readAsStringSync()) as Map;

    expect((vJson['pieces'] as List).map((pRoom) => (pRoom as Map)['nom']), ['Cave']);
  });

  test('les alertes en cours sont écrites pour le widget', () async {
    await seed({'Salon': 2, 'Bureau': 19});

    await writeHomeWidget(pFolder: vFolder, pNow: vNow);
    final vJson = jsonDecode(File('${vFolder.path}/widget.json').readAsStringSync()) as Map;

    expect(vJson['alertes'], ['Gel : Salon (2,0 °C)']);
  });

  test('sans alerte, la liste est vide', () async {
    await seed({'Salon': 20});

    await writeHomeWidget(pFolder: vFolder, pNow: vNow);
    final vJson = jsonDecode(File('${vFolder.path}/widget.json').readAsStringSync()) as Map;

    expect(vJson['alertes'], isEmpty);
  });

  test('le plan est écrit pour le widget du plan quand il existe', () async {
    await seed({'Salon': 20, 'Bureau': 19});
    await FileHousePlanStore(File('${vFolder.path}/plan-maison.json')).save(
      const HousePlan(
        rooms: [
          PlanRoom(
            name: 'Salon',
            floor: 0,
            zones: [PlanZone(x: 0, y: 0, width: 4000, depth: 3000)],
          ),
        ],
      ),
    );

    await writeHomeWidget(pFolder: vFolder, pNow: vNow);
    final vJson = jsonDecode(File('${vFolder.path}/plan-widget.json').readAsStringSync()) as Map;

    final vFloor = (vJson['etages'] as List).first as Map;

    expect((vFloor['pieces'] as List).map((pRoom) => (pRoom as Map)['nom']), ['Salon']);
  });

  test('sans plan, le fichier du widget du plan est retiré', () async {
    await seed({'Salon': 20});
    File('${vFolder.path}/plan-widget.json').writeAsStringSync('{}');

    await writeHomeWidget(pFolder: vFolder, pNow: vNow);

    expect(File('${vFolder.path}/plan-widget.json').existsSync(), isFalse);
  });
}
