import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/comfort.dart';
import 'package:home/logic/daikin.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/reading.dart';

// 2026-12-07 est un lundi
final _now = DateTime(2026, 12, 7, 14);
const _host = '192.168.1.20';
const _unit = AcUnit(name: 'Salon', host: _host, sensorName: 'TP357 (1A2B)');
const _comfort = ScheduleSlot(
  weekdays: {1, 2, 3, 4, 5, 6, 7},
  minute: 0,
  profile: ProfileKind.comfort,
);

DaikinControl _control() => const DaikinControl(
  power: false,
  modeCode: '4',
  setpoint: '22.0',
  humidity: '0',
  fanRate: 'A',
  fanDirection: '0',
);

Sensor _sensor(double pTemp, {int pMinutesAgo = 0}) => Sensor(
  name: 'TP357 (1A2B)',
  readings: [
    Reading(
      at: _now.subtract(Duration(minutes: pMinutesAgo)),
      temp: pTemp,
      humidity: 50,
    ),
  ],
);

List<PlanSkip> _skips({
  double pTemp = 21.5,
  int pMinutesAgo = 0,
  bool pRoom = true,
  List<AcUnit> pUnits = const [_unit],
  Map<String, DateTime> pLastRuns = const {},
  Map<String, DateTime> pWindowSince = const {},
}) {
  final vSkips = <PlanSkip>[];
  evaluatePlan(
    pRooms: pRoom
        ? const [
            Room(acHost: _host, schedule: [_comfort]),
          ]
        : const [],
    pRules: const [],
    pVacation: null,
    pUnits: pUnits,
    pSensors: [_sensor(pTemp, pMinutesAgo: pMinutesAgo)],
    pControls: {_host: _control()},
    pNow: _now,
    pLastRuns: pLastRuns,
    pWindowSince: pWindowSince,
    pSkips: vSkips,
  );

  return vSkips;
}

void main() {
  test('pièce à la cible : rien à faire, avec la mesure, la cible et l\'origine', () {
    final vSkip = _skips().single;

    expect(vSkip.kind, 'au-point');
    expect(vSkip.text, startsWith('rien à faire : pièce à 21,5 °C (capteur TP357 (1A2B)), cible'));
    expect(vSkip.text, contains('planning confort, jour normal'));
  });

  test('mesure trop vieille : le plan le dit avec l\'âge et la limite', () {
    final vSkip = _skips(pMinutesAgo: 180).single;

    expect(vSkip.kind, 'mesure-perimee');
    expect(vSkip.text, contains('vieille de 3 h 00'));
  });

  test('capteur introuvable ou clim sans état : motif distinct', () {
    final vMissing = _skips(
      pUnits: const [AcUnit(name: 'Salon', host: _host, sensorName: 'autre')],
    ).single;

    expect(vMissing.kind, 'sans-mesure');
    expect(vMissing.text, contains('« autre » introuvable'));
  });

  test('fenêtre ouverte : combien de temps la clim reste au repos', () {
    final vSkip = _skips(pWindowSince: {_host: _now.subtract(const Duration(minutes: 10))}).single;

    expect(vSkip.kind, 'fenetre');
    expect(vSkip.text, contains('encore 20 min'));
  });

  test('clim sans pièce : hors plan', () {
    expect(_skips(pRoom: false).single.kind, 'hors-plan');
  });

  test('commande retenue par l\'écart minimal', () {
    final vCold = <PlanCommand>[];
    final vResult = evaluatePlan(
      pRooms: const [
        Room(acHost: _host, schedule: [_comfort]),
      ],
      pRules: const [],
      pVacation: null,
      pUnits: const [_unit],
      pSensors: [_sensor(17)],
      pControls: {_host: _control()},
      pNow: _now,
    );
    vCold.addAll(vResult.commands);
    final vSkip = _skips(
      pTemp: 17,
      pLastRuns: {vCold.single.lastRunKey: _now.subtract(const Duration(minutes: 2))},
    ).single;

    expect(vSkip.kind, 'ecart');
    expect(vSkip.text, contains('commande retenue, écart minimal'));
  });
}
