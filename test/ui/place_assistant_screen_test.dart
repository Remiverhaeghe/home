import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/place_list.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/place_list_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/place_list_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/place_assistant_screen.dart';

import '../support/localized.dart';

void main() {
  late HouseController vHouse;

  Future<void> open(WidgetTester pTester) async {
    pTester.view.physicalSize = const Size(800, 1800);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    final vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'a',
          readings: [Reading(at: DateTime(2026, 12, 1), temp: 20.5, humidity: 55)],
        ),
        const Sensor(name: 'b'),
        const Sensor(name: 'c'),
      ]),
    );
    await vSensors.load();
    final vList = PlaceListController(MemoryPlaceListStore(const PlaceList(['Salon', 'Cuisine'])));
    await vList.load();
    vHouse = HouseController(
      MemoryHouseStore(const House(places: {'c': SensorPlace(room: 'Cave')})),
    );
    await vHouse.load();
    await pTester.pumpWidget(
      localized(PlaceAssistantScreen(sensors: vSensors, house: vHouse, places: vList)),
    );
    await pTester.pumpAndSettle();
  }

  testWidgets('un capteur après l\'autre : pièce et niveau touchés, puis passer', (pTester) async {
    await open(pTester);

    expect(find.text('1 sur 2'), findsOneWidget);
    expect(find.byKey(const Key('assistant-name')), findsOneWidget);
    expect(find.text('20,5 °C · 55 %'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('assistant-floor-1')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('assistant-room-Salon')));
    await pTester.pumpAndSettle();

    expect(vHouse.house.placeOf('a').room, 'Salon');
    expect(vHouse.house.placeOf('a').floor, 1);
    expect(find.text('2 sur 2'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('assistant-skip')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('assistant-done')), findsOneWidget);
    expect(vHouse.house.placeOf('b').room, '');
  });

  testWidgets('un capteur peut être rangé dehors', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('assistant-outdoor')));
    await pTester.pumpAndSettle();

    expect(vHouse.house.placeOf('a').outdoor, isTrue);
  });
}
