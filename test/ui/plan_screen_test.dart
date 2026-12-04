import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/comfort.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/plan_screen.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

void main() {
  const vHost = '192.168.1.20';
  final vNow = DateTime(2026, 12, 1, 12);
  late MemoryPlanStore vStore;
  late PlanController vPlan;
  late AcController vAc;
  late SensorsController vSensors;
  DateTimeRange? vChosen;

  Future<void> open(WidgetTester pTester, {List<AcUnit>? pUnits, double pTemp = 20}) async {
    pTester.view.physicalSize = const Size(800, 1800);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    vAc = AcController(
      MemoryAcStore(pUnits ?? [const AcUnit(name: 'Salon', host: vHost)]),
      FakeDaikinLink(),
    );
    vSensors = SensorsController(
      MemorySensorStore([
        Sensor(
          name: 'Salon',
          readings: [Reading(at: vNow, temp: pTemp, humidity: 50)],
        ),
      ]),
    );
    vStore = MemoryPlanStore();
    vPlan = PlanController(vStore, vAc, vSensors);
    await vAc.load();
    await vSensors.load();
    await pTester.pumpWidget(
      localized(
        PlanScreen(
          plan: vPlan,
          ac: vAc,
          sensors: vSensors,
          pickRange: (_) async => vChosen,
          clock: () => vNow,
        ),
      ),
    );
  }

  setUp(() => vChosen = null);

  testWidgets('sans climatisation, l\'écran invite à en ajouter une', (pTester) async {
    await open(pTester, pUnits: []);

    expect(find.textContaining('Ajoute d\'abord une climatisation'), findsOneWidget);
  });

  testWidgets('monter une température l\'enregistre avec le planning par défaut', (pTester) async {
    await open(pTester);
    expect(find.text('Confort : 21,0 °C'), findsOneWidget);

    await pTester.tap(find.byTooltip('Monter Confort'));
    await pTester.pump();
    await pTester.tap(find.byTooltip('Baisser Nuit'));
    await pTester.pump();

    expect(find.text('Confort : 21,5 °C'), findsOneWidget);
    expect(find.text('Nuit : 16,5 °C'), findsOneWidget);
    expect(vStore.saved.rooms.single.targets.comfort, 21.5);
    expect(vStore.saved.rooms.single.schedule, isNotEmpty);
  });

  testWidgets('une température reste entre 10 et 30 °C', (pTester) async {
    await open(pTester);
    await vPlan.setRoom(
      const Room(
        acHost: vHost,
        targets: RoomTargets(comfort: 30, night: 10),
        schedule: defaultSchedule,
      ),
    );
    await pTester.pump();

    await pTester.tap(find.byTooltip('Monter Confort'));
    await pTester.pump();
    await pTester.tap(find.byTooltip('Baisser Nuit'));
    await pTester.pump();

    expect(vStore.saved.rooms.single.targets.comfort, 30);
    expect(vStore.saved.rooms.single.targets.night, 10);
  });

  testWidgets('programmer puis annuler une absence', (pTester) async {
    await open(pTester);
    vChosen = DateTimeRange(start: DateTime(2026, 12, 18), end: DateTime(2026, 12, 27));

    await pTester.tap(find.text('Programmer une absence'));
    await pTester.pump();

    expect(vStore.saved.vacation?.from, DateTime(2026, 12, 18));
    expect(vStore.saved.vacation?.until, DateTime(2026, 12, 28));
    expect(find.textContaining('Absent du'), findsOneWidget);

    await pTester.tap(find.text('Annuler l\'absence'));
    await pTester.pump();

    expect(vStore.saved.vacation, isNull);
    expect(find.text('Programmer une absence'), findsOneWidget);
  });

  testWidgets('une absence qui commence aujourd\'hui demande confirmation', (pTester) async {
    await open(pTester);
    vChosen = DateTimeRange(start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 3));

    await pTester.tap(find.text('Programmer une absence'));
    await pTester.pumpAndSettle();
    expect(find.text('Lancer l\'absence ?'), findsOneWidget);
    expect(vStore.saved.vacation, isNull);

    await pTester.tap(find.byKey(const Key('absence-cancel')));
    await pTester.pumpAndSettle();
    expect(vStore.saved.vacation, isNull);

    await pTester.tap(find.text('Programmer une absence'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('absence-confirm')));
    await pTester.pumpAndSettle();
    expect(vStore.saved.vacation?.from, DateTime(2026, 12, 1));
  });

  testWidgets('renoncer au choix des dates ne programme rien', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Programmer une absence'));
    await pTester.pump();

    expect(vStore.saved.vacation, isNull);
  });

  testWidgets('une alerte de gel est affichée', (pTester) async {
    await open(pTester, pTemp: 3);

    expect(find.textContaining('risque de gel'), findsOneWidget);
    expect(find.text('Aucune alerte.'), findsNothing);
  });

  testWidgets('le seuil d\'humidité se règle et s\'enregistre', (pTester) async {
    await open(pTester);
    final vSlider = find.widgetWithText(Column, 'Alerte d\'humidité');
    await pTester.ensureVisible(vSlider);
    expect(find.textContaining('dépasse 70 %'), findsOneWidget);

    await vPlan.setHumidityAlertAt(66);
    await pTester.pump();

    expect(find.textContaining('dépasse 66 %'), findsOneWidget);
    expect(vStore.saved.humidityAlertAt, 66);
  });

  testWidgets('sans alerte, l\'écran le dit', (pTester) async {
    await open(pTester);

    expect(find.text('Aucune alerte.'), findsOneWidget);
  });

  testWidgets('un coup de chaud se lance depuis la pièce, puis s\'arrête', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Invité, enfant malade'));
    await pTester.pumpAndSettle();
    expect(find.text('Coup de chaud : Salon'), findsOneWidget);
    expect(find.text('Douche'), findsNothing);
    await pTester.tap(find.text('Invité'));
    await pTester.pumpAndSettle();
    expect(find.text('21,0 °C'), findsOneWidget);
    expect(find.text('480 min'), findsOneWidget);
    await pTester.tap(find.widgetWithText(FilledButton, 'Démarrer'));
    await pTester.pumpAndSettle();

    expect(vPlan.boostOf(vHost, vNow)!.temp, 21);
    expect(find.textContaining('Coup de chaud jusqu\''), findsOneWidget);

    await pTester.tap(find.textContaining('Coup de chaud jusqu\''));
    await pTester.pumpAndSettle();
    await pTester.tap(find.widgetWithText(TextButton, 'Arrêter'));
    await pTester.pumpAndSettle();

    expect(vPlan.boostOf(vHost, vNow), isNull);
  });

  testWidgets('douche, bain et lessive ne figurent que sur la salle de bain', (pTester) async {
    await open(
      pTester,
      pUnits: [
        const AcUnit(name: 'Salon', host: vHost),
        const AcUnit(name: 'Salle de bain', host: '192.168.1.21'),
      ],
    );

    expect(find.text('Douche, bain, lessive'), findsOneWidget);
    expect(find.text('Invité, enfant malade'), findsOneWidget);

    await pTester.tap(find.text('Douche, bain, lessive'));
    await pTester.pumpAndSettle();

    expect(find.text('Coup de chaud : Salle de bain'), findsOneWidget);
    expect(find.text('Douche'), findsOneWidget);
    expect(find.text('Lessive'), findsOneWidget);
    expect(find.text('Invité'), findsNothing);
  });

  testWidgets('annuler le coup de chaud ne change rien', (pTester) async {
    await open(pTester);

    await pTester.tap(find.text('Invité, enfant malade'));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Annuler'));
    await pTester.pumpAndSettle();

    expect(vPlan.boosts, isEmpty);
  });
}
