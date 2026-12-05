import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/automations.dart';
import 'package:home/logic/daikin.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/rule_check.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 14);
  const vUnit = AcUnit(name: 'Salon', host: '10.0.0.2', sensorName: 'S1');
  const vRule = AutoRule(
    name: 'Chaud',
    acHost: '10.0.0.2',
    metric: AutoMetric.temperature,
    side: AutoSide.above,
    threshold: 24,
    action: AutoActionKind.powerOff,
  );
  final vOn = DaikinControl(
    power: true,
    modeCode: '4',
    setpoint: '21.0',
    humidity: '0',
    fanRate: 'A',
    fanDirection: '0',
  );

  Sensor sensor(double pTemp, {Duration pAge = const Duration(minutes: 5)}) => Sensor(
    name: 'S1',
    readings: [Reading(at: vNow.subtract(pAge), temp: pTemp, humidity: 50)],
  );

  RuleVerdict verdict({
    List<AcUnit> pUnits = const [vUnit],
    List<Sensor>? pSensors,
    Map<String, DaikinControl>? pControls,
    DateTime? pLastRun,
    AutoRule pRule = vRule,
    bool? pStoveOn,
  }) => runRuleCheck(
    pRule: pRule,
    pUnits: pUnits,
    pSensors: pSensors ?? [sensor(26)],
    pControls: pControls ?? {'10.0.0.2': vOn},
    pNow: vNow,
    pLastRun: pLastRun,
    pStoveOn: pStoveOn,
  ).verdict;

  test('la règle se déclencherait quand tout est réuni', () {
    expect(verdict(), RuleVerdict.wouldFire);
  });

  test('chaque obstacle donne son verdict, dans l\'ordre des contrôles', () {
    expect(
      verdict(
        pUnits: const [AcUnit(name: 'Salon', host: '10.0.0.2')],
      ),
      RuleVerdict.noSensor,
    );
    expect(verdict(pControls: {}), RuleVerdict.noState);
    expect(verdict(pSensors: const []), RuleVerdict.noReading);
    expect(verdict(pSensors: [sensor(26, pAge: const Duration(hours: 5))]), RuleVerdict.readingOld);
    expect(verdict(pSensors: [sensor(20)]), RuleVerdict.thresholdNotMet);
    expect(verdict(pControls: {'10.0.0.2': vOn.copyWith(power: false)}), RuleVerdict.alreadyDone);
  });

  test('le délai minimal dit combien de temps il reste', () {
    final vCheck = runRuleCheck(
      pRule: vRule,
      pUnits: const [vUnit],
      pSensors: [sensor(26)],
      pControls: {'10.0.0.2': vOn},
      pNow: vNow,
      pLastRun: vNow.subtract(const Duration(minutes: 5)),
    );

    expect(vCheck.verdict, RuleVerdict.tooSoon);
    expect(vCheck.wait, vRule.minGap - const Duration(minutes: 5));
  });

  test('une condition en plus qui ne tient pas retient la règle', () {
    const vWithStove = AutoRule(
      name: 'Chaud',
      acHost: '10.0.0.2',
      metric: AutoMetric.temperature,
      side: AutoSide.above,
      threshold: 24,
      action: AutoActionKind.powerOff,
      conditions: [AutoCondition.stove(pOn: true)],
    );

    expect(verdict(pRule: vWithStove, pStoveOn: false), RuleVerdict.conditionNotMet);
    expect(verdict(pRule: vWithStove, pStoveOn: true), RuleVerdict.wouldFire);
  });
}
