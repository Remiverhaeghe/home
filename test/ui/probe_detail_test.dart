import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/probes.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/room_spots.dart';
import 'package:home/ui/probe_detail_screen.dart';
import 'package:home/ui/probes_section.dart';
import 'package:home/ui/rooms_spots_section.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 20);
  final vLog = const ProbeLog()
      .record('clim:h', vNow.subtract(const Duration(hours: 1)), 21, pHumidity: 47)
      .record('clim:h', vNow, 21.5, pHumidity: 48);

  testWidgets('une sonde avec un trou de plusieurs heures se dessine sans erreur', (pTester) async {
    final vGapped = [
      for (final vMinutes in [0, 5, 10, 15, 400, 405, 410])
        (at: vNow.subtract(Duration(minutes: 420 - vMinutes)), temp: 20.0 + vMinutes / 100),
    ];

    await pTester.pumpWidget(
      localized(
        ProbeDetailScreen(
          name: 'Clim salon',
          readings: [
            for (final vPoint in vGapped)
              ProbeReading(at: vPoint.at, temp: vPoint.temp, humidity: 50),
          ],
          overlay: const [],
          overlayName: '',
          onEditPlace: () {},
        ),
      ),
    );

    expect(pTester.takeException(), isNull);
    expect(find.text('Sonde Clim salon'), findsOneWidget);
  });

  testWidgets('la fiche d\'une sonde montre température, humidité et comparaison', (pTester) async {
    await pTester.pumpWidget(
      localized(
        ProbeDetailScreen(
          name: 'Clim salon',
          readings: readingsOf(vLog),
          overlay: [(at: vNow, temp: 20)],
          overlayName: 'Salon',
          onEditPlace: () {},
        ),
      ),
    );

    expect(find.text('Sonde Clim salon'), findsOneWidget);
    expect(find.text('21,5 °C'), findsWidgets);
    expect(find.byKey(const Key('probe-humidity')), findsOneWidget);
    expect(find.text('Humidité : 48 %'), findsOneWidget);
    expect(find.byKey(const Key('probe-overlay')), findsOneWidget);
    expect(find.byKey(const Key('probe-edit-place')), findsOneWidget);
  });

  testWidgets('sans humidité ni comparaison, ces lignes disparaissent', (pTester) async {
    await pTester.pumpWidget(
      localized(
        ProbeDetailScreen(
          name: 'Poêle',
          readings: readingsOf(const ProbeLog().record('poele', vNow, 24)),
        ),
      ),
    );

    expect(find.byKey(const Key('probe-humidity')), findsNothing);
    expect(find.byKey(const Key('probe-overlay')), findsNothing);
    expect(find.byKey(const Key('csv-export')), findsNothing);
  });

  testWidgets('l\'export CSV de la sonde passe par son propre texte', (pTester) async {
    String? vName;
    String? vText;
    await pTester.pumpWidget(
      localized(
        ProbeDetailScreen(
          name: 'Clim salon',
          readings: readingsOf(vLog),
          saveFile: (pFile, pBytes) async {
            vName = pFile;
            vText = utf8.decode(Uint8List.fromList(pBytes));

            return true;
          },
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('csv-export')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('csv-all')));
    await pTester.pumpAndSettle();

    expect(vName, 'home-Clim-salon.csv');
    expect(vText, contains('2026-12-07 20:00;21,5;48,0'));
  });

  testWidgets('toucher une sonde ouvre sa fiche', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ProbesSection(
            names: const {'clim:h': 'Clim salon'},
            log: vLog,
            house: const House(),
            sensors: [
              Sensor(
                name: 'S1',
                readings: [Reading(at: vNow, temp: 20, humidity: 50)],
              ),
            ],
            onPlace: (_, _) async {},
          ),
        ),
      ),
    );

    await pTester.tap(find.text('Sondes du poêle et des clims'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('probe-clim:h')));
    await pTester.pumpAndSettle();

    expect(find.text('Sonde Clim salon'), findsOneWidget);
  });

  testWidgets('la moyenne, les doutes d\'emplacement et la stratification s\'affichent', (
    pTester,
  ) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: RoomsSpotsSection(
            rooms: [
              RoomSpots(
                room: 'Salon',
                temps: [
                  SpotTemp(source: 'Bas', temp: 15, at: vNow),
                  SpotTemp(source: 'Mur', temp: 19, at: vNow),
                  SpotTemp(source: 'Poêle', temp: 24, at: vNow, spot: SensorSpot.heat),
                ],
              ),
            ],
            stratifications: const [Stratification(room: 'Salon', floor: 18, high: 21)],
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('spots-mean-Salon')), findsOneWidget);
    expect(find.byKey(const Key('spots-misplaced-Bas')), findsOneWidget);
    expect(find.byKey(const Key('spots-misplaced-Poêle')), findsNothing);
    expect(find.byKey(const Key('strat-Salon')), findsOneWidget);
    expect(find.byKey(const Key('strat-advice')), findsOneWidget);
  });

  testWidgets('la période de la courbe se choisit : 24 h garde le dernier jour', (pTester) async {
    final vLong = const ProbeLog()
        .record('clim:h', vNow.subtract(const Duration(days: 10)), 15)
        .record('clim:h', vNow.subtract(const Duration(days: 3)), 18)
        .record('clim:h', vNow.subtract(const Duration(hours: 2)), 20)
        .record('clim:h', vNow, 22);

    await pTester.pumpWidget(
      localized(ProbeDetailScreen(name: 'Clim salon', readings: readingsOf(vLong))),
    );

    // Une semaine au départ : le relevé de 10 jours est écarté, le graduation basse est 18
    expect(find.text('18,0 °C'), findsOneWidget);
    await pTester.tap(find.text('24 h'));
    await pTester.pump();
    expect(find.text('20,0 °C'), findsWidgets);
    expect(find.text('18,0 °C'), findsNothing);
    await pTester.tap(find.text('Tout'));
    await pTester.pump();
    expect(find.text('15,0 °C'), findsOneWidget);
  });
}

List<ProbeReading> readingsOf(ProbeLog pLog) => pLog.series.values.first;
