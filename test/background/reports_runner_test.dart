import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/runners/reports_runner.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/settings_group.dart';
import 'package:home/storage/file_sensor_store.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/weather_store.dart';

import '../support/fake_background.dart';

void main() {
  // Lundi 7 décembre 2026, 20 h 30
  final vNow = DateTime(2026, 12, 7, 20, 30);
  late Directory vFolder;
  late BackgroundFiles vFiles;
  late FakeAlertNotifier vNotifier;

  setUp(() async {
    vFolder = Directory.systemTemp.createTempSync('home_reports_test');
    vFiles = BackgroundFiles(vFolder);
    vNotifier = FakeAlertNotifier();
    await FileSensorStore(File('${vFolder.path}/capteurs.json')).save([
      Sensor(
        name: 'Salon',
        readings: [Reading(at: vNow.subtract(const Duration(hours: 1)), temp: 20, humidity: 50)],
      ),
    ]);
    await FileHouseStore(
      File('${vFolder.path}/maison.json'),
    ).save(const House(places: {'Salon': SensorPlace(room: 'Salon', floor: 0)}));
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Future<int> run([DateTime? pAt]) =>
      sendReportsIfDue(pFolder: vFolder, pNow: pAt ?? vNow, pNotifier: vNotifier);

  test('sans interrupteur, rien ne part', () async {
    expect(await run(), 0);
    expect(vNotifier.summaries, isEmpty);
  });

  test('bilan du soir : une fois par jour, pas avant 20 h', () async {
    await vFiles.setEveningEnabled(pOn: true);

    expect(await run(DateTime(2026, 12, 8, 19)), 0);
    expect(await run(DateTime(2026, 12, 8, 20, 30)), 0);
    expect(vNotifier.summaries, isEmpty);
  });

  test('bilan du soir envoyé puis marqué', () async {
    await vFiles.setEveningEnabled(pOn: true);

    expect(await run(), 1);
    expect(vNotifier.summaries.single, contains('Bilan de la journée'));
    expect(await run(vNow.add(const Duration(minutes: 5))), 0);
  });

  test(
    'le bilan du soir ajoute les conseils de demain quand des prévisions récentes existent',
    () async {
      await vFiles.setEveningEnabled(pOn: true);
      await FileWeatherStore(File('${vFolder.path}/meteo.json')).saveForecast([
        for (var vHour = 0; vHour < 24; vHour++)
          Reading(at: DateTime(2026, 12, 8, vHour), temp: -3, humidity: 80),
      ], vNow.subtract(const Duration(hours: 1)));

      expect(await run(), 1);
      expect(vNotifier.summaries.single, contains('Demain : gel annoncé'));
    },
  );

  group('rappel de sauvegarde', () {
    // Dimanche 6 décembre 2026, 20 h 30
    final vSunday = DateTime(2026, 12, 6, 20, 30);

    Future<void> prepare() async {
      await vFiles.setEveningEnabled(pOn: true);
      await FileSensorStore(File('${vFolder.path}/capteurs.json')).save([
        Sensor(
          name: 'Salon',
          readings: [
            Reading(at: vSunday.subtract(const Duration(hours: 1)), temp: 20, humidity: 50),
          ],
        ),
      ]);
    }

    test('le dimanche, sans sauvegarde, le bilan du soir le rappelle', () async {
      await prepare();

      expect(await run(vSunday), 1);
      expect(vNotifier.summaries.single, contains('Aucune sauvegarde faite'));
    });

    test('une sauvegarde ancienne est rappelée avec son âge', () async {
      await prepare();
      File('${vFolder.path}/derniere-sauvegarde.txt').writeAsStringSync('2026-10-01T10:00:00');

      expect(await run(vSunday), 1);
      expect(vNotifier.summaries.single, contains('Dernière sauvegarde il y a 66 jours'));
    });

    test('une sauvegarde récente ne déclenche aucun rappel', () async {
      await prepare();
      File('${vFolder.path}/derniere-sauvegarde.txt').writeAsStringSync('2026-12-01T10:00:00');

      expect(await run(vSunday), 1);
      expect(vNotifier.summaries.single, isNot(contains('sauvegarde')));
    });

    test('un autre jour que le dimanche, pas de rappel', () async {
      await vFiles.setEveningEnabled(pOn: true);

      expect(await run(), 1);
      expect(vNotifier.summaries.single, isNot(contains('sauvegarde')));
    });
  });

  test('des prévisions trop vieilles ne changent pas le bilan du soir', () async {
    await vFiles.setEveningEnabled(pOn: true);
    await FileWeatherStore(File('${vFolder.path}/meteo.json')).saveForecast([
      for (var vHour = 0; vHour < 24; vHour++)
        Reading(at: DateTime(2026, 12, 8, vHour), temp: -3, humidity: 80),
    ], vNow.subtract(const Duration(days: 2)));

    expect(await run(), 1);
    expect(vNotifier.summaries.single, isNot(contains('Demain')));
  });

  test('l\'heure choisie du soir est respectée, une valeur illisible ramène à 20 h', () async {
    await vFiles.setEveningEnabled(pOn: true);
    await vFiles.setEveningStartHour(22);

    expect(await run(), 0);

    await SettingsGroup(vFolder).put('bilan_soir_heure.txt', 'abc');
    expect(await vFiles.eveningStartHour(), 20);
  });

  test('rapport du lundi : seulement le lundi, une fois', () async {
    await vFiles.setWeeklyEnabled(pOn: true);

    expect(await run(DateTime(2026, 12, 8, 20, 30)), 0);
    expect(await run(), 1);
    expect(vNotifier.summaries.single, contains('Bilan de la semaine'));
    expect(await run(vNow.add(const Duration(hours: 1))), 0);
  });

  test('sans relevé, rien n\'est marqué comme envoyé', () async {
    await vFiles.setEveningEnabled(pOn: true);

    expect(await run(vNow.add(const Duration(days: 1))), 0);
    expect(await vFiles.lastEvening(), isNull);
  });
}
