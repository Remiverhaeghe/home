import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/boost.dart';
import 'package:home/logic/comfort.dart';
import 'package:home/logic/house_calendar.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/scenarios.dart';
import 'package:home/state/ac_controller.dart';
import 'package:home/state/plan_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/ac_store.dart';
import 'package:home/storage/plan_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/calendar_screen.dart';
import 'package:home/ui/plan_scenarios_section.dart';
import 'package:home/ui/schedule_screen.dart';
import 'package:home/ui/schedule_simulation_section.dart';

import '../support/fake_daikin.dart';
import '../support/localized.dart';

const _salon = AcUnit(name: 'Salon', host: '192.168.1.20');
const _chambre = AcUnit(name: 'Chambre', host: '192.168.1.21');

const _slots = [
  ScheduleSlot(weekdays: {1, 2, 3, 4, 5}, minute: 390, profile: ProfileKind.comfort),
  ScheduleSlot(weekdays: {1, 2, 3, 4, 5}, minute: 1350, profile: ProfileKind.night),
];

void main() {
  // Lundi 7 décembre 2026.
  final vNow = DateTime(2026, 12, 7, 18, 30);
  late PlanController vPlan;

  Future<void> prepare(WidgetTester pTester, {List<Room>? pRooms}) async {
    pTester.view.physicalSize = const Size(900, 1600);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    vPlan = PlanController(
      MemoryPlanStore(
        PlanSettings(
          rooms:
              pRooms ??
              [
                Room(
                  acHost: _salon.host,
                  targets: const RoomTargets(comfort: 21),
                  schedule: _slots,
                ),
                Room(acHost: _chambre.host),
              ],
        ),
      ),
      AcController(MemoryAcStore([_salon, _chambre]), FakeDaikinLink()),
      SensorsController(MemorySensorStore()),
    );
    await vPlan.load();
  }

  testWidgets('le réveil chauffe les pièces cochées avant leur début de confort', (pTester) async {
    await prepare(pTester);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ScenariosSection(
            plan: vPlan,
            clock: () => vNow,
            rooms: {_salon.host: 'Salon', _chambre.host: 'Chambre'},
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('scenario-wake')));
    await pTester.pumpAndSettle();
    expect(pTester.widget<FilledButton>(find.byKey(const Key('wake-confirm'))).onPressed, isNull);

    await pTester.tap(find.byKey(Key('wake-${_salon.host}')));
    await pTester.tap(find.byKey(Key('wake-${_chambre.host}')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('wake-confirm')));
    await pTester.pumpAndSettle();

    final vWakes = vPlan.boosts.where((pBoost) => pBoost.kind == BoostKind.wake).toList();
    expect(vWakes, hasLength(2));
    final vSalon = vWakes.firstWhere((pBoost) => pBoost.host == _salon.host);
    expect(vSalon.from, DateTime(2026, 12, 8, 6, 30).subtract(wakeLead));
    expect(vSalon.temp, 21);
    final vChambre = vWakes.firstWhere((pBoost) => pBoost.host == _chambre.host);
    expect(vChambre.from, nightEnd(vNow).subtract(wakeLead));
  });

  testWidgets('invités : les pièces cochées restent au confort jusqu\'à 23 h 30, puis on annule', (
    pTester,
  ) async {
    await prepare(pTester);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ListenableBuilder(
            listenable: vPlan,
            builder: (_, _) => ScenariosSection(
              plan: vPlan,
              clock: () => vNow,
              rooms: {_salon.host: 'Salon', _chambre.host: 'Chambre'},
            ),
          ),
        ),
      ),
    );

    await pTester.tap(find.byKey(const Key('scenario-guests')));
    await pTester.pumpAndSettle();
    expect(find.text('Quelles pièces chauffer pour les invités ?'), findsOneWidget);
    await pTester.tap(find.byKey(Key('wake-${_salon.host}')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('wake-confirm')));
    await pTester.pumpAndSettle();

    final vBoost = vPlan.boosts.single;
    expect(vBoost.kind, BoostKind.guest);
    expect(vBoost.host, _salon.host);
    expect(vBoost.temp, 21);
    expect(vBoost.until, vNow.add(Duration(minutes: guestsMinutes(vNow))));
    expect(pTester.widget<FilterChip>(find.byKey(const Key('scenario-guests'))).selected, isTrue);

    await pTester.tap(find.byKey(const Key('scenario-guests')));
    await pTester.pumpAndSettle();
    expect(vPlan.boosts.where((pBoost) => pBoost.isLiveAt(vNow)), isEmpty);
  });

  testWidgets('le télétravail de demain se coche et se décoche', (pTester) async {
    await prepare(pTester);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: ListenableBuilder(
            listenable: vPlan,
            builder: (_, _) => ScenariosSection(plan: vPlan, clock: () => vNow),
          ),
        ),
      ),
    );
    final vChip = find.byKey(const Key('scenario-remote-tomorrow'));
    expect(pTester.widget<FilterChip>(vChip).selected, isFalse);

    await pTester.tap(vChip);
    await pTester.pumpAndSettle();
    expect(isRemoteOn(vPlan.calendar, DateTime(2026, 12, 8)), isTrue);
    expect(isRemoteOn(vPlan.calendar, vNow), isFalse);

    await pTester.tap(vChip);
    await pTester.pumpAndSettle();
    expect(isRemoteOn(vPlan.calendar, DateTime(2026, 12, 8)), isFalse);
  });

  test('la soirée avec des invités dure jusqu\'à 23 h 30, deux heures au moins', () {
    expect(guestsMinutes(DateTime(2026, 12, 7, 18, 30)), 300);
    expect(guestsMinutes(DateTime(2026, 12, 7, 22)), guestsMinMinutes);
    expect(tomorrowOf(DateTime(2026, 12, 31, 20)), DateTime(2027, 1, 1));
  });

  testWidgets('la simulation montre le jour choisi et suit le calendrier', (pTester) async {
    await prepare(pTester);
    await vPlan.setCalendar(HouseCalendar(overrides: {DateTime(2026, 12, 8): DayOverride.rest}));
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: ScheduleSimulationSection(plan: vPlan, host: _salon.host, clock: () => vNow),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('sim-390')), findsOneWidget);
    expect(find.byKey(const Key('sim-1350')), findsOneWidget);
    expect(find.textContaining('Ce jour suit le calendrier'), findsNothing);

    await pTester.tap(find.byKey(const Key('sim-day-1')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('sim-390')), findsNothing);
    expect(find.textContaining('Ce jour suit le calendrier'), findsOneWidget);
  });

  testWidgets('copier un jour remplace les plages des jours cochés', (pTester) async {
    await prepare(pTester);
    await pTester.pumpWidget(
      localized(ScheduleScreen(plan: vPlan, unit: _salon, clock: () => vNow)),
    );

    await pTester.tap(find.byKey(const Key('schedule-copy-day')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('copy-to-day-6')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('copy-confirm')));
    await pTester.pumpAndSettle();

    final vSaturday = vPlan
        .roomOf(_salon.host)!
        .schedule
        .where((pSlot) => pSlot.weekdays.contains(6))
        .map((pSlot) => pSlot.minute)
        .toList();
    expect(vSaturday..sort(), [390, 1350]);
  });

  testWidgets('copier le planning sur une autre pièce le lui donne', (pTester) async {
    await prepare(pTester);
    await pTester.pumpWidget(
      localized(
        ScheduleScreen(plan: vPlan, unit: _salon, others: const [_chambre], clock: () => vNow),
      ),
    );

    await pTester.tap(find.byKey(const Key('schedule-copy-room')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(Key('copy-to-${_chambre.host}')));
    await pTester.pumpAndSettle();

    expect(vPlan.roomOf(_chambre.host)!.schedule, hasLength(2));
  });

  testWidgets('une plage de repos marque chaque jour choisi', (pTester) async {
    await prepare(pTester);
    await pTester.pumpWidget(
      localized(
        CalendarScreen(
          plan: vPlan,
          clock: () => vNow,
          pickRange: (_) async =>
              DateTimeRange(start: DateTime(2026, 12, 21), end: DateTime(2026, 12, 23)),
        ),
      ),
    );
    await pTester.pumpAndSettle();

    await pTester.tap(find.byKey(const Key('calendar-rest-range')));
    await pTester.pumpAndSettle();

    expect(vPlan.calendar.overrides.keys, [
      DateTime(2026, 12, 21),
      DateTime(2026, 12, 22),
      DateTime(2026, 12, 23),
    ]);
    expect(vPlan.calendar.overrides.values.toSet(), {DayOverride.rest});
  });
}
