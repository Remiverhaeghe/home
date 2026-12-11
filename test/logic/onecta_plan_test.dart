import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/automations.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_account.dart';
import 'package:home/logic/onecta_plan.dart';
import 'package:home/logic/comfort.dart';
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

// Pièce à planning vide : profil éco à 20 °C, donc une mesure à 15 °C fait chauffer
final _room = Room(acHost: _host, targets: const RoomTargets(eco: 20));

ProbeLog _probes(double pTemp, {Duration pAge = const Duration(minutes: 10)}) => ProbeLog({
  _host: [ProbeReading(at: _now.subtract(pAge), temp: pTemp)],
});

List<OnectaPlanAction> _plan({
  OnectaClim? pClim,
  ProbeLog? pProbes,
  List<Room>? pRooms,
  VacationMode? pVacation,
  Map<String, DateTime> pLastRuns = const {},
}) => evaluateOnectaPlan(
  pRooms: pRooms ?? [_room],
  pClims: [pClim ?? _clim()],
  pProbes: pProbes ?? _probes(15),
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
    expect(vActions.single.setpoint, 20);
    expect(vActions.single.reason, PlanReason.comfort);
  });

  test('une clim en froid repasse en chaud', () {
    final vActions = _plan(pClim: _clim(pOn: true, pMode: OnectaMode.cooling));

    expect(vActions.single.mode, OnectaMode.heating);
  });

  test('sans pièce, hors ligne, sans mesure récente ou pendant l\'écart : rien', () {
    expect(_plan(pRooms: const []), isEmpty);
    expect(_plan(pClim: _clim(pOnline: false)), isEmpty);
    expect(_plan(pProbes: const ProbeLog()), isEmpty);
    expect(_plan(pProbes: _probes(15, pAge: const Duration(hours: 4))), isEmpty);
    expect(
      _plan(pLastRuns: {'$_host|comfort': _now.subtract(const Duration(minutes: 5))}),
      isEmpty,
    );
  });

  test('le capteur choisi pour la clim décide à la place de la sonde, même sans sonde', () {
    final vSensor = Sensor(
      name: 'TP357 (1A2B)',
      readings: [Reading(at: _now.subtract(const Duration(minutes: 10)), temp: 15, humidity: 50)],
    );
    final vActions = evaluateOnectaPlan(
      pRooms: [_room],
      pClims: [_clim()],
      pProbes: const ProbeLog(),
      pNow: _now,
      pSensors: [vSensor],
      pSensorLinks: {_clim().key: 'TP357 (1A2B)'},
    );

    expect(vActions, hasLength(1));
    expect(vActions.single.power, isTrue);
    expect(vActions.single.reason, PlanReason.comfort);
  });

  test('un capteur choisi sans mesure laisse la sonde de la clim décider', () {
    const vEmpty = Sensor(name: 'TP357 (1A2B)', readings: []);
    final vActions = evaluateOnectaPlan(
      pRooms: [_room],
      pClims: [_clim()],
      pProbes: _probes(15),
      pNow: _now,
      pSensors: [vEmpty],
      pSensorLinks: {_clim().key: 'TP357 (1A2B)'},
    );

    expect(vActions, hasLength(1));
  });

  // Capteur relié vieux de six heures, mais dont l'historique permet de comparer à la sonde, qui
  // lit trois degrés de plus que la pièce.
  Sensor oldSensor() => Sensor(
    name: 'TP357 (1A2B)',
    readings: [
      for (var vHour = 12; vHour >= 6; vHour--)
        Reading(at: _now.subtract(Duration(hours: vHour)), temp: 18, humidity: 50),
    ],
  );

  ProbeLog calibratedProbes(double pLast, {Duration pAge = const Duration(minutes: 10)}) =>
      ProbeLog({
        _host: [
          for (var vHour = 12; vHour >= 6; vHour--)
            ProbeReading(at: _now.subtract(Duration(hours: vHour)), temp: 21),
          ProbeReading(at: _now.subtract(pAge), temp: pLast),
        ],
      });

  test('capteur relié périmé : la sonde de la clim, corrigée de son écart, décide et le dit', () {
    final vActions = evaluateOnectaPlan(
      pRooms: [_room],
      pClims: [_clim()],
      pProbes: calibratedProbes(18),
      pNow: _now,
      pSensors: [oldSensor()],
      pSensorLinks: {_clim().key: 'TP357 (1A2B)'},
    );

    expect(vActions, hasLength(1));
    expect(vActions.single.power, isTrue);
    expect(vActions.single.roomTemp, 15);
    expect(vActions.single.roomTempFromClim, isTrue);
    expect(vActions.single.why, contains('sonde de la clim'));
  });

  test('sonde trop chaude près de l\'unité : corrigée, elle ne coupe plus la clim à tort', () {
    final vActions = evaluateOnectaPlan(
      pRooms: [_room],
      pClims: [_clim(pOn: true)],
      pProbes: calibratedProbes(22.5),
      pNow: _now,
      pSensors: [oldSensor()],
      pSensorLinks: {_clim().key: 'TP357 (1A2B)'},
    );

    // 22,5 °C lus moins 3 °C d'écart = 19,5 °C dans la pièce, sous les 20 °C visés : pas de coupure.
    expect(vActions.where((pAction) => !pAction.power), isEmpty);
  });

  test('capteur relié périmé sans mesures communes avec la sonde : le plan ne s\'y fie pas', () {
    final vOld = Sensor(
      name: 'TP357 (1A2B)',
      readings: [Reading(at: _now.subtract(const Duration(hours: 6)), temp: 25, humidity: 50)],
    );
    final vActions = evaluateOnectaPlan(
      pRooms: [_room],
      pClims: [_clim()],
      pProbes: _probes(15),
      pNow: _now,
      pSensors: [vOld],
      pSensorLinks: {_clim().key: 'TP357 (1A2B)'},
    );

    expect(vActions, isEmpty);
  });

  test('capteur relié périmé et sonde périmée : le plan ne fait rien', () {
    final vActions = evaluateOnectaPlan(
      pRooms: [_room],
      pClims: [_clim()],
      pProbes: calibratedProbes(18, pAge: const Duration(hours: 6)),
      pNow: _now,
      pSensors: [oldSensor()],
      pSensorLinks: {_clim().key: 'TP357 (1A2B)'},
    );

    expect(vActions, isEmpty);
  });

  test('l\'écart de lecture du cloud pour le plan double la nuit', () {
    expect(onectaPlanGapAt(DateTime(2026, 12, 7, 14)), onectaPlanGap);
    expect(onectaPlanGapAt(DateTime(2026, 12, 7, 23, 30)), onectaPlanGap * 2);
    expect(onectaPlanGapAt(DateTime(2026, 12, 8, 5, 59)), onectaPlanGap * 2);
    expect(onectaPlanGapAt(DateTime(2026, 12, 8, 6)), onectaPlanGap);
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
      pRooms: [_room],
      pClims: [_clim()],
      pProbes: _probes(15),
      pNow: _now,
      pOffPeak: const OffPeak(startHour: 22, endHour: 6),
    );

    expect(vActions, hasLength(1));
  });

  group('règles de seuil sur une clim du cloud', () {
    // Éco à 25 °C et mesure autour de 25 °C : le confort ne décide rien, seule la règle peut agir
    final vCalmRoom = Room(acHost: _host, targets: const RoomTargets(eco: 25));
    final vCool = AutoRule(
      name: 'Trop chaud',
      acHost: _host,
      metric: AutoMetric.temperature,
      side: AutoSide.above,
      threshold: 25,
      action: AutoActionKind.cool,
    );

    List<OnectaPlanAction> withRules(
      List<AutoRule> pRules, {
      double pTemp = 25.3,
      List<Sensor> pSensors = const [],
    }) => evaluateOnectaPlan(
      pRooms: [vCalmRoom],
      pClims: [_clim()],
      pProbes: _probes(pTemp),
      pNow: _now,
      pRules: pRules,
      pSensors: pSensors,
    );

    test('la règle de température met la clim du cloud en froid', () {
      final vActions = withRules([vCool]);

      expect(vActions, hasLength(1));
      expect(vActions.single.power, isTrue);
      expect(vActions.single.mode, OnectaMode.cooling);
      expect(vActions.single.reason, PlanReason.rule);
      expect(withRules([vCool], pTemp: 24.8), isEmpty);
    });

    test('une règle d\'humidité ne s\'applique pas : le cloud n\'a pas cette mesure', () {
      final vHumidity = AutoRule(
        name: 'Sec',
        acHost: _host,
        metric: AutoMetric.humidity,
        side: AutoSide.below,
        threshold: 30,
        action: AutoActionKind.cool,
      );

      expect(withRules([vHumidity]), isEmpty);
    });

    test('une condition sur un autre capteur est lue dans les capteurs donnés', () {
      final vConditional = AutoRule(
        name: 'Poêle chaud',
        acHost: _host,
        metric: AutoMetric.temperature,
        side: AutoSide.above,
        threshold: 25,
        action: AutoActionKind.cool,
        conditions: const [
          AutoCondition.sensor(
            sensorName: 'Poêle (9F)',
            metric: AutoMetric.temperature,
            side: AutoSide.above,
            threshold: 22,
          ),
        ],
      );
      final vWarm = Sensor(
        name: 'Poêle (9F)',
        readings: [Reading(at: _now.subtract(const Duration(minutes: 5)), temp: 25, humidity: 40)],
      );
      final vCold = Sensor(
        name: 'Poêle (9F)',
        readings: [Reading(at: _now.subtract(const Duration(minutes: 5)), temp: 18, humidity: 40)],
      );

      expect(withRules([vConditional], pSensors: [vWarm]), hasLength(1));
      expect(withRules([vConditional], pSensors: [vCold]), isEmpty);
      expect(withRules([vConditional]), isEmpty);
    });
  });
}
