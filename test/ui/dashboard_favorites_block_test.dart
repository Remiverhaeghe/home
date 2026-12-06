import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/dashboard_prefs.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/room_link.dart';
import 'package:home/state/pellet_controller.dart';
import 'package:home/state/plan_devices.dart';
import 'package:home/storage/pellet_store.dart';
import 'package:home/ui/dashboard_favorites_block.dart';

import '../support/fake_pellet.dart';
import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 12, 6, 12);
  const vStove = PlanDeviceInfo(
    kind: PlanDeviceKind.stove,
    ref: 'poele',
    name: 'Poêle',
    on: true,
    target: 20,
  );

  Future<PlanCommands> commands() async {
    final vPellet = PelletController(
      MemoryPelletStore(
        const PelletStove(name: 'Poêle', host: '192.168.1.60', serial: 'S', password: 'P'),
      ),
      FakePelletLink(),
    );
    await vPellet.load();

    return PlanCommands(pellet: vPellet);
  }

  Widget block(
    List<String> pFavorites,
    PlanCommands pCommands, {
    ValueNotifier<RoomRequest?>? pLinks,
  }) => localized(
    Scaffold(
      body: DashboardFavoritesBlock(
        favorites: pFavorites,
        infos: const [vStove],
        commands: pCommands,
        sensors: [
          Sensor(
            name: 'a',
            readings: [Reading(at: vNow, temp: 21.5, humidity: 50)],
          ),
        ],
        house: const House(places: {'a': SensorPlace(room: 'Salon', floor: 0)}),
        now: vNow,
        links: pLinks,
      ),
    ),
  );

  testWidgets('un appareil épinglé a ses commandes, une pièce épinglée ouvre sa fiche', (
    pTester,
  ) async {
    final vLinks = ValueNotifier<RoomRequest?>(null);
    await pTester.pumpWidget(
      block(
        [deviceFavorite('stove', 'poele'), roomFavorite('Salon')],
        await commands(),
        pLinks: vLinks,
      ),
    );

    expect(find.byKey(const Key('dash-favorites')), findsOneWidget);
    expect(find.byKey(const Key('dash-favorite-poele-power')), findsOneWidget);
    expect(find.text('21,5 °C'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('dash-favorite-piece:Salon')));
    expect(vLinks.value?.room, 'Salon');
  });

  testWidgets('un favori dont la source a disparu ne montre rien', (pTester) async {
    await pTester.pumpWidget(
      block([deviceFavorite('clim', 'disparue'), roomFavorite('Cave')], await commands()),
    );

    expect(find.byKey(const Key('dash-favorites')), findsNothing);
  });
}
