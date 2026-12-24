import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/probes.dart';
import 'package:home/logic/room_spots.dart';
import 'package:home/ui/probes_section.dart';
import 'package:home/ui/rooms_spots_section.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 20);

  testWidgets('les sondes montrent leur pièce, leur position et leur dernière température', (
    pTester,
  ) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ProbesSection(
            names: const {'poele': 'Poêle', 'clim:h': 'Clim salon'},
            log: const ProbeLog().record('poele', vNow, 24.2),
            house: const House(
              places: {'poele': SensorPlace(room: 'Salon', floor: 0, spot: SensorSpot.heat)},
            ),
            onPlace: (_, _) async {},
            clock: () => vNow.add(const Duration(hours: 5)),
          ),
        ),
      ),
    );

    expect(find.text('Sondes du poêle et des clims'), findsOneWidget);
    await pTester.tap(find.text('Sondes du poêle et des clims'));
    await pTester.pumpAndSettle();
    expect(find.text('Salon · Près d\'une source de chaleur'), findsOneWidget);
    expect(find.text('24,2 °C'), findsOneWidget);
    expect(find.text('Pièce non précisée'), findsOneWidget);
    // Dernier relevé il y a 5 h : orange ; la sonde sans relevé n'a pas de rond
    expect(find.byKey(const Key('probe-light-poele')), findsOneWidget);
    expect(find.byKey(const Key('probe-light-clim:h')), findsNothing);
    expect(find.text('–'), findsOneWidget);
  });

  testWidgets('la liste des sondes est repliée et se déplie d\'un toucher', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: ProbesSection(
              names: const {'poele': 'Poêle'},
              log: const ProbeLog(),
              house: const House(),
              onPlace: (_, _) async {},
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('probes-tile')), findsOneWidget);
    expect(find.byKey(const Key('probe-poele')), findsNothing);

    await pTester.tap(find.text('Sondes du poêle et des clims'));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('probe-poele')), findsOneWidget);
  });

  testWidgets('sans sonde, rien', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ProbesSection(
            names: const {},
            log: const ProbeLog(),
            house: const House(),
            onPlace: (_, _) async {},
          ),
        ),
      ),
    );

    expect(find.text('Sondes du poêle et des clims'), findsNothing);
  });

  testWidgets('les écarts d\'une pièce sont listés avec leur position', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: RoomsSpotsSection(
            rooms: [
              RoomSpots(
                room: 'Salon',
                temps: [
                  SpotTemp(source: 'Salon', temp: 19.5, at: vNow, spot: SensorSpot.floor),
                  SpotTemp(source: 'Poêle', temp: 24, at: vNow),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Écarts dans une même pièce'), findsOneWidget);
    expect(find.text('Écart 4,5 °C'), findsOneWidget);
    expect(find.text('Salon (Au sol) : 19,5 °C'), findsOneWidget);
    expect(find.text('Poêle : 24,0 °C'), findsOneWidget);
  });
}
