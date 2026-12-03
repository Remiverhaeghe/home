import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_plan.dart';
import 'package:home/logic/plan.dart';
import 'package:home/logic/probes.dart';
import 'package:home/logic/vacation.dart';

// 2026-12-07 est un lundi
final _now = DateTime(2026, 12, 7, 14);

OnectaClim _clim({bool pOn = false, bool pOnline = true, OnectaMode? pMode = OnectaMode.heating}) =>
    OnectaClim(
      deviceId: 'd',
      embeddedId: 'c',
      name: 'Salon',
      on: pOn,
      mode: pMode,
      setpoint: 20,
      online: pOnline,
    );

final _host = onectaHostOf(_clim());

ProbeLog _probes(double pTemp, {Duration pAge = const Duration(minutes: 10)}) =>
    ProbeLog({
      _host: [ProbeReading(at: _now.subtract(pAge), temp: pTemp)],
    });

List<OnectaPlanAction> _plan({
  OnectaClim? pClim,
  ProbeLog? pProbes,
  List<Room>? pRooms,
  VacationMode? pVacation,
  Map<String, DateTime> pLastRuns = const {},
}) => evaluateOnectaPlan(
  pRooms: pRooms ?? [Room(acHost: _host)],
  pClims: [pClim ?? _clim()],
  pProbes: pProbes ?? _probes(18),
  pNow: _now,
  pVacation: pVacation,
  pLastRuns: pLastRuns,
);

void main() {
  test('la clim du cloud chauffe quand la pièce est sous la température de confort', () {
    final vActions = _plan();

    expect(vActions, hasLength(1));
    expect(vActions.single.power, isTrue);
    expect(vActions.single.mode, OnectaMode.heating);
    expect(vActions.single.setpoint, greaterThan(18));
    expect(vActions.single.reason, PlanReason.comfort);
  });

  test('elle est éteinte quand la pièce est assez chaude', () {
    final vActions = _plan(pClim: _clim(pOn: true), pProbes: _probes(24));

    expect(vActions.single.power, isFalse);
    expect(vActions.single.mode, isNull);
    expect(vActions.single.setpoint, isNull);
  });

  test('une clim en froid repasse en chaud', () {
    final vActions = _plan(pClim: _clim(pOn: true, pMode: OnectaMode.cooling));

    expect(vActions.single.mode, OnectaMode.heating);
  });

  test('sans pièce, hors ligne, sans mesure récente ou pendant l\'écart : rien', () {
    expect(_plan(pRooms: const []), isEmpty);
    expect(_plan(pClim: _clim(pOnline: false)), isEmpty);
    expect(_plan(pProbes: const ProbeLog()), isEmpty);
    expect(_plan(pProbes: _probes(18, pAge: const Duration(hours: 4))), isEmpty);
    expect(
      _plan(pLastRuns: {'$_host|comfort': _now.subtract(const Duration(minutes: 5))}),
      isEmpty,
    );
  });

  test('en absence, le plan garde le hors-gel', () {
    final vVacation = VacationMode(from: DateTime(2026, 12, 1), until: DateTime(2026, 12, 20));
    final vActions = _plan(pVacation: vVacation, pProbes: _probes(4));

    expect(vActions.single.reason, PlanReason.vacation);
    expect(vActions.single.power, isTrue);
  });

  test('les heures creuses du coût sont transmises au plan', () {
    // Pas d'effet visible ici : on vérifie seulement que la plage ne casse pas la décision
    final vActions = evaluateOnectaPlan(
      pRooms: [Room(acHost: _host)],
      pClims: [_clim()],
      pProbes: _probes(18),
      pNow: _now,
      pOffPeak: const OffPeak(startHour: 22, endHour: 6),
    );

    expect(vActions, hasLength(1));
  });
}
