import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/gateway.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/pellet.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/room_link.dart';
import 'package:home/logic/site_budget.dart';
import 'package:home/logic/tp357.dart';
import 'package:home/storage/background_files.dart';
import 'package:home/storage/gateway_store.dart';
import 'package:home/ui/dashboard_extra_blocks.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 21);

  Widget page(Widget pChild) => localized(Scaffold(body: SingleChildScrollView(child: pChild)));

  testWidgets('alertes : une alerte de gel est nommée, sans alerte on le dit', (pTester) async {
    final vCold = Sensor(
      name: 'Garage',
      readings: [Reading(at: vNow, temp: -2, humidity: 50)],
    );
    await pTester.pumpWidget(
      page(DashboardAlertsBlock(sensors: [vCold], house: const House(), now: vNow)),
    );
    expect(find.textContaining('Gel : Garage'), findsOneWidget);

    final vFine = Sensor(
      name: 'Salon',
      readings: [Reading(at: vNow, temp: 20, humidity: 50)],
    );
    await pTester.pumpWidget(
      page(DashboardAlertsBlock(sensors: [vFine], house: const House(), now: vNow)),
    );
    expect(find.byKey(const Key('dash-alerts-none')), findsOneWidget);
  });

  testWidgets('à surveiller : une pile annoncée faible s\'ajoute, même sans autre alerte', (
    pTester,
  ) async {
    final vFolder = Directory.systemTemp.createTempSync('home_dash_battery');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.runAsync(() async {
      await vFiles.noteBattery('Salon', Tp357Battery.low, vNow.subtract(const Duration(hours: 3)));
    });
    final vFine = Sensor(
      name: 'Salon',
      readings: [Reading(at: vNow, temp: 20, humidity: 50)],
    );
    await pTester.pumpWidget(
      page(
        DashboardAlertsBlock(
          attention: true,
          sensors: [vFine],
          house: const House(),
          now: vNow,
          files: vFiles,
        ),
      ),
    );
    for (var vTry = 0; vTry < 40; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await pTester.pump();
    }

    expect(find.byKey(const Key('dash-attention')), findsOneWidget);
    expect(find.byKey(const Key('dash-battery-Salon')), findsOneWidget);
  });

  testWidgets('à surveiller : une passerelle muette est signalée, une qui entend non', (
    pTester,
  ) async {
    final vFolder = Directory.systemTemp.createTempSync('home_dash_gateway');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    final vFine = Sensor(
      name: 'Salon',
      readings: [Reading(at: vNow, temp: 20, humidity: 50)],
    );
    Future<void> show(GatewayState pState) async {
      await pTester.runAsync(
        () => FileGatewayStore.inFolder(
          vFolder,
        ).save(Gateway(host: '192.168.1.40', token: 'abcdefgh', lastSync: vNow, state: pState)),
      );
      await pTester.pumpWidget(
        page(
          DashboardAlertsBlock(
            key: UniqueKey(),
            attention: true,
            sensors: [vFine],
            house: const House(),
            now: vNow,
            files: vFiles,
          ),
        ),
      );
      for (var vTry = 0; vTry < 20; vTry++) {
        await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await pTester.pump();
      }
    }

    await show(const GatewayState(heard: 2, total: 2));
    expect(find.byKey(const Key('dash-gateway-silent')), findsNothing);

    await show(const GatewayState(heard: 0, total: 2));
    expect(find.byKey(const Key('dash-gateway-silent')), findsOneWidget);
    expect(find.byKey(const Key('dash-attention')), findsOneWidget);
  });

  testWidgets('à surveiller : pile pleine, rien à signaler', (pTester) async {
    final vFolder = Directory.systemTemp.createTempSync('home_dash_battery_full');
    addTearDown(() => vFolder.deleteSync(recursive: true));
    final vFiles = BackgroundFiles(vFolder);
    await pTester.runAsync(() async {
      await vFiles.noteBattery('Salon', Tp357Battery.full, vNow);
    });
    final vFine = Sensor(
      name: 'Salon',
      readings: [Reading(at: vNow, temp: 20, humidity: 50)],
    );
    await pTester.pumpWidget(
      page(
        DashboardAlertsBlock(
          attention: true,
          sensors: [vFine],
          house: const House(),
          now: vNow,
          files: vFiles,
        ),
      ),
    );
    for (var vTry = 0; vTry < 10; vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await pTester.pump();
    }

    expect(find.byKey(const Key('dash-attention-none')), findsOneWidget);
  });

  testWidgets('à surveiller : rien quand tout va bien, le gel avant l\'humidité sinon', (
    pTester,
  ) async {
    final vFine = Sensor(
      name: 'Salon',
      readings: [Reading(at: vNow, temp: 20, humidity: 50)],
    );
    await pTester.pumpWidget(
      page(
        DashboardAlertsBlock(attention: true, sensors: [vFine], house: const House(), now: vNow),
      ),
    );
    expect(find.byKey(const Key('dash-attention')), findsNothing);
    expect(find.byKey(const Key('dash-attention-none')), findsOneWidget);

    final vWet = Sensor(
      name: 'Cave',
      readings: [Reading(at: vNow, temp: 12, humidity: 85)],
    );
    final vCold = Sensor(
      name: 'Garage',
      readings: [Reading(at: vNow, temp: -2, humidity: 50)],
    );
    await pTester.pumpWidget(
      page(
        DashboardAlertsBlock(
          attention: true,
          sensors: [vWet, vCold],
          house: const House(),
          now: vNow,
        ),
      ),
    );

    expect(find.text('À surveiller'), findsOneWidget);
    expect(
      pTester.getTopLeft(find.byKey(const Key('dash-alert-Garage|frost'))).dy,
      lessThan(pTester.getTopLeft(find.byKey(const Key('dash-alert-Cave|humidity'))).dy),
    );
    expect(dashboardAlerts([vWet, vCold], const House(), vNow).first.sensorName, 'Garage');
  });

  testWidgets('une alerte dit la pièce du capteur, pas seulement son identifiant', (pTester) async {
    const vHouse = House(places: {'A4:C1': SensorPlace(room: 'Garage', floor: 0, area: 20)});
    final vCold = Sensor(
      name: 'A4:C1',
      readings: [Reading(at: vNow, temp: -2, humidity: 50)],
    );
    final vNamed = Sensor(
      name: 'A4:C1',
      label: 'Capteur du fond',
      readings: [Reading(at: vNow, temp: -2, humidity: 50)],
    );

    expect(dashboardAlerts([vCold], vHouse, vNow).single.display, 'Garage (A4:C1)');
    expect(dashboardAlerts([vNamed], vHouse, vNow).single.display, 'Garage (Capteur du fond)');
    expect(dashboardAlerts([vNamed], const House(), vNow).single.display, 'Capteur du fond');
    expect(dashboardAlerts([vCold], const House(), vNow).single.display, 'A4:C1');
  });

  testWidgets('poêle : allumé avec sa consigne, éteint, ou sans réponse', (pTester) async {
    await pTester.pumpWidget(
      page(
        const DashboardHeatingBlock(
          state: PelletState(
            isOn: true,
            phase: PelletPhase.running,
            code: 7,
            roomC: 19.5,
            targetC: 21,
            powerLevel: 3,
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('dash-stove-on')), findsOneWidget);
    expect(find.textContaining('consigne'), findsOneWidget);

    await pTester.pumpWidget(
      page(
        const DashboardHeatingBlock(
          state: PelletState(
            isOn: false,
            phase: PelletPhase.off,
            code: 0,
            roomC: 18,
            targetC: 21,
            powerLevel: 0,
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('dash-stove-off')), findsOneWidget);

    await pTester.pumpWidget(page(const DashboardHeatingBlock(state: null)));
    expect(find.textContaining('Pas de poêle relié'), findsOneWidget);
  });

  testWidgets('budget : rien, dépensé seul, reste et dépassement', (pTester) async {
    final vItem = BudgetItem(
      at: DateTime(2026, 11, 20),
      room: 'Salon',
      label: 'Parquet',
      amount: 600,
    );
    await pTester.pumpWidget(page(const DashboardBudgetBlock(data: SiteBudgetData())));
    expect(find.text('Aucune dépense saisie pour l\'instant.'), findsOneWidget);

    await pTester.pumpWidget(page(DashboardBudgetBlock(data: SiteBudgetData(items: [vItem]))));
    expect(find.text('Dépensé : 600,00 €'), findsOneWidget);

    await pTester.pumpWidget(
      page(
        DashboardBudgetBlock(
          data: SiteBudgetData(items: [vItem], planned: const {'Salon': 700}),
        ),
      ),
    );
    expect(find.text('Dépensé : 600,00 € sur 700,00 €, reste 100,00 €'), findsOneWidget);

    await pTester.pumpWidget(
      page(
        DashboardBudgetBlock(
          data: SiteBudgetData(items: [vItem], planned: const {'Salon': 500}),
        ),
      ),
    );
    expect(find.text('Dépensé : 600,00 € sur 500,00 €, dépassé de 100,00 €'), findsOneWidget);
  });

  testWidgets('pièces : une pastille par pièce, toucher la demande', (pTester) async {
    final vSensor = Sensor(
      name: 'S1',
      readings: [Reading(at: vNow, temp: 19, humidity: 50)],
    );
    const vHouse = House(places: {'S1': SensorPlace(room: 'Salon', floor: 0)});
    final vLinks = ValueNotifier<RoomRequest?>(null);
    await pTester.pumpWidget(
      page(DashboardRoomsBlock(sensors: [vSensor], house: vHouse, links: vLinks)),
    );

    await pTester.tap(find.byKey(const Key('dash-room-Salon')));
    await pTester.pump();

    expect(vLinks.value?.room, 'Salon');

    await pTester.pumpWidget(
      page(const DashboardRoomsBlock(sensors: [], house: House(), links: null)),
    );
    expect(find.textContaining('Aucune pièce'), findsOneWidget);
  });

  testWidgets('pièces : un feu par pièce, gris quand les capteurs sont figés', (pTester) async {
    Sensor sensor(String pName, double pTemp, DateTime pAt) => Sensor(
      name: pName,
      readings: [Reading(at: pAt, temp: pTemp, humidity: 50)],
    );
    const vHouse = House(
      places: {
        'S1': SensorPlace(room: 'Salon', floor: 0),
        'S2': SensorPlace(room: 'Chambre', floor: 1),
        'S3': SensorPlace(room: 'Cuisine', floor: 0),
      },
    );
    await pTester.pumpWidget(
      page(
        DashboardRoomsBlock(
          sensors: [
            sensor('S1', 21, vNow),
            sensor('S2', 14, vNow),
            sensor('S3', 21, vNow.subtract(const Duration(days: 2))),
          ],
          house: vHouse,
          links: null,
          now: vNow,
        ),
      ),
    );

    Icon light(String pRoom) => pTester.widget<Icon>(find.byKey(Key('dash-room-light-$pRoom')));
    expect(light('Salon').icon, Icons.check_circle);
    expect(light('Chambre').icon, Icons.cancel);
    expect(light('Cuisine').icon, Icons.pause_circle_outline);
  });

  testWidgets('courbes : une ligne par capteur de l\'intérieur, pas ceux de dehors', (
    pTester,
  ) async {
    final vIn = Sensor(
      name: 'S1',
      readings: [
        Reading(at: vNow.subtract(const Duration(hours: 2)), temp: 19, humidity: 50),
        Reading(at: vNow, temp: 21, humidity: 50),
      ],
    );
    final vOut = Sensor(
      name: 'S2',
      readings: [Reading(at: vNow, temp: 3, humidity: 80)],
    );
    const vHouse = House(
      places: {
        'S1': SensorPlace(room: 'Salon'),
        'S2': SensorPlace(outdoor: true),
      },
    );

    await pTester.pumpWidget(page(DashboardCurvesBlock(sensors: [vIn, vOut], house: vHouse)));

    expect(find.byKey(const Key('dash-curve-S1')), findsOneWidget);
    expect(find.byKey(const Key('dash-curve-S2')), findsNothing);
    expect(find.textContaining('21'), findsOneWidget);

    await pTester.pumpWidget(page(const DashboardCurvesBlock(sensors: [], house: House())));
    expect(find.byKey(const Key('dash-curves-none')), findsOneWidget);
  });
}
