import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/boost.dart';
import 'package:home/logic/comfort.dart';
import 'package:home/logic/daikin.dart';
import 'package:home/logic/house_calendar.dart';
import 'package:home/logic/onecta_plan.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/vacation.dart';

// 2026-12-07 est un lundi
final _now = DateTime(2026, 12, 7, 14);
const _host = '192.168.1.20';
const _unit = AcUnit(name: 'Salon', host: _host, sensorName: 'TP357 (1A2B)');
const _all = {1, 2, 3, 4, 5, 6, 7};

DaikinControl _control({bool pPower = false}) => DaikinControl(
  power: pPower,
  modeCode: '4',
  setpoint: '22.0',
  humidity: '0',
  fanRate: 'A',
  fanDirection: '0',
);

Sensor _sensor(List<Reading> pReadings) => Sensor(name: 'TP357 (1A2B)', readings: pReadings);

Reading _reading(double pTemp, {int pMinutesAgo = 0}) =>
    Reading(at: _now.subtract(Duration(minutes: pMinutesAgo)), temp: pTemp, humidity: 50);

Room _room(List<ScheduleSlot> pSlots) => Room(acHost: _host, schedule: pSlots);

PlanCommand _single({
  required Room pRoom,
  Sensor? pSensor,
  DaikinControl? pControl,
  HouseCalendar? pCalendar,
  VacationMode? pVacation,
  Map<String, Boost> pBoosts = const {},
  bool pStove = false,
}) {
  final vResult = evaluatePlan(
    pRooms: [pRoom],
    pRules: const [],
    pVacation: pVacation,
    pCalendar: pCalendar,
    pUnits: const [_unit],
    pSensors: [pSensor ?? _sensor([_reading(17)])],
    pControls: {_host: pControl ?? _control()},
    pNow: _now,
    pBoosts: pBoosts,
    pStoveRunning: pStove,
  );

  return vResult.commands.single;
}

void main() {
  const vComfortAllDay = ScheduleSlot(weekdays: _all, minute: 0, profile: ProfileKind.comfort);

  test('la commande dit que le planning est suivi, le jour lu et la mesure', () {
    final vCommand = _single(pRoom: _room(const [vComfortAllDay]));

    expect(vCommand.detail, 'planning confort, jour normal');
    expect(vCommand.roomTemp, 17);
    expect(vCommand.sensorName, 'TP357 (1A2B)');
  });

  test('un jour de repos ou de télétravail sans plages dédiées est dit', () {
    final vRest = HouseCalendar(overrides: {DateTime(2026, 12, 7): DayOverride.rest});
    final vRemote = HouseCalendar(overrides: {DateTime(2026, 12, 7): DayOverride.remote});
    final vRoom = _room(const [vComfortAllDay]);

    expect(_single(pRoom: vRoom, pCalendar: vRest).detail, contains('jour de repos'));
    expect(
      _single(pRoom: vRoom, pCalendar: vRemote).detail,
      contains('télétravail sans plages dédiées'),
    );
  });

  test('un jour de télétravail avec ses plages le dit', () {
    final vRemote = HouseCalendar(overrides: {DateTime(2026, 12, 7): DayOverride.remote});
    final vRoom = _room(const [
      ScheduleSlot(weekdays: {remoteDayKey}, minute: 0, profile: ProfileKind.comfort),
    ]);

    expect(_single(pRoom: vRoom, pCalendar: vRemote).detail, contains('jour de télétravail'));
  });

  test('le préchauffage est nommé, avec l\'heure de la plage et celle du départ', () {
    // Montée de 3 °C en une heure mesurée la veille, plage de confort à 15 h
    final vSensor = _sensor([
      _reading(18, pMinutesAgo: 28 * 60),
      _reading(21, pMinutesAgo: 27 * 60),
      _reading(18.5),
    ]);
    final vRoom = _room(const [
      ScheduleSlot(weekdays: _all, minute: 0, profile: ProfileKind.eco),
      ScheduleSlot(weekdays: _all, minute: 15 * 60, profile: ProfileKind.comfort),
    ]);
    final vCommand = _single(pRoom: vRoom, pSensor: vSensor);

    expect(vCommand.detail, startsWith('préchauffage : plage de confort à 15:00, départ à '));
    expect(vCommand.detail, contains('planning éco, jour normal'));
  });

  test('un coup de chaud est nommé avec son heure de fin', () {
    final vBoost = Boost(
      host: _host,
      kind: BoostKind.shower,
      temp: 24,
      until: DateTime(2026, 12, 7, 15, 30),
    );
    final vCommand = _single(
      pRoom: _room(const [vComfortAllDay]),
      pBoosts: {_host: vBoost},
    );

    expect(vCommand.detail, startsWith('coup de chaud (shower) jusqu\'à 15:30'));
  });

  test('l\'absence dit jusqu\'à quand la maison reste hors gel', () {
    final vVacation = VacationMode(
      from: DateTime(2026, 12, 1),
      until: DateTime(2026, 12, 20, 18),
    );
    final vCommand = _single(
      pRoom: _room(const [vComfortAllDay]),
      pVacation: vVacation,
      pSensor: _sensor([_reading(5)]),
    );

    expect(vCommand.detail, 'absence jusqu\'au 20/12 18:00, hors gel');
  });

  test('la fenêtre ouverte dit la chute qui l\'a déclenchée', () {
    final vSensor = _sensor([_reading(22, pMinutesAgo: 8), _reading(20.5)]);
    final vCommand = _single(
      pRoom: _room(const [vComfortAllDay]),
      pSensor: vSensor,
      pControl: _control(pPower: true),
    );

    expect(vCommand.reason, PlanReason.windowOpen);
    expect(vCommand.detail, contains('chute de 1,5 °C ou plus en 10 min'));
  });

  test('le poêle explique l\'arrêt de la clim qui chauffait', () {
    final vCommand = _single(
      pRoom: _room(const [vComfortAllDay]),
      pSensor: _sensor([_reading(19)]),
      pControl: _control(pPower: true),
      pStove: true,
    );

    expect(vCommand.reason, PlanReason.stove);
    expect(vCommand.detail, contains('poêle en marche'));
  });

  test('la phrase du journal réunit raison, mesure, cible et origine', () {
    expect(
      planWhyText(
        PlanReason.comfort,
        18.5,
        21,
        pSource: 'capteur Salon',
        pDetail: 'planning confort, jour normal',
      ),
      'plan : confort, pièce à 18,5 °C (capteur Salon), cible 21,0 °C ; '
      'planning confort, jour normal',
    );
  });
}
