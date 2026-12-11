import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/clim_timers.dart';
import 'package:home/logic/daikin.dart';

// 2026-12-07 est un lundi
const _all = {1, 2, 3, 4, 5, 6, 7};

ClimTimer _timer({
  Set<int> pDays = _all,
  int pMinute = 17 * 60 + 30,
  bool pOn = true,
  DaikinMode? pMode = DaikinMode.heat,
  double? pSetpoint = 21,
}) => ClimTimer(
  host: 'onecta:a',
  weekdays: pDays,
  minute: pMinute,
  on: pOn,
  mode: pMode,
  setpoint: pSetpoint,
);

void main() {
  test('chaque mode est gardé, la consigne seulement pour auto, froid et chaud', () {
    for (final vMode in DaikinMode.values) {
      final vTimer = _timer(pMode: vMode, pSetpoint: 22.3).normalized()!;

      expect(vTimer.mode, vMode);
      expect(vTimer.setpoint, timerModeHasSetpoint(vMode) ? 22.5 : isNull);
    }
  });

  test('normalisation : consigne bornée, arrêt sans mode, mode chaud par défaut', () {
    expect(_timer(pSetpoint: 40).normalized()!.setpoint, 30);
    expect(_timer(pSetpoint: 5).normalized()!.setpoint, 16);
    final vOff = _timer(pOn: false).normalized()!;
    expect(vOff.mode, isNull);
    expect(vOff.setpoint, isNull);
    expect(_timer(pMode: null).normalized()!.mode, DaikinMode.heat);
    expect(_timer(pMinute: 5000).normalized()!.minute, 1439);
  });

  test('sans jour valide ou sans clim, rien n\'est rangé', () {
    expect(_timer(pDays: {0, 8}).normalized(), isNull);
    expect(const ClimTimer(host: ' ', weekdays: {1}, minute: 0, on: false).normalized(), isNull);
  });

  test('aller-retour JSON, entrées invalides écartées, contenu abîmé = liste vide', () {
    final vJson = climTimersJson([_timer(), _timer(pOn: false, pMinute: 22 * 60)]);

    expect(parseClimTimers(vJson), hasLength(2));
    expect(parseClimTimers(vJson).first.timeLabel, '17:30');
    expect(parseClimTimers('{"timers":[1,{"host":3}]}'), isEmpty);
    expect(parseClimTimers('pas du json'), isEmpty);
    expect(parseClimTimers('[]'), isEmpty);
    expect(parseClimTimers('{"timers":5}'), isEmpty);
  });

  test('due à l\'heure, rattrapée 2 h, puis sautée ; une fois par jour ; jours respectés', () {
    final vTimer = _timer(pDays: {1});

    expect(dueTimers([vTimer], DateTime(2026, 12, 7, 17, 29), {}), isEmpty);
    expect(dueTimers([vTimer], DateTime(2026, 12, 7, 17, 30), {}), hasLength(1));
    expect(dueTimers([vTimer], DateTime(2026, 12, 7, 19, 30), {}), hasLength(1));
    expect(dueTimers([vTimer], DateTime(2026, 12, 7, 19, 31), {}), isEmpty);
    expect(dueTimers([vTimer], DateTime(2026, 12, 8, 17, 30), {}), isEmpty);

    final vRuns = markTimerRan({'vieux': '2026-12-01'}, vTimer, DateTime(2026, 12, 7, 17, 31));

    expect(vRuns, {vTimer.key: '2026-12-07'});
    expect(dueTimers([vTimer], DateTime(2026, 12, 7, 18), vRuns), isEmpty);
  });

  test('la phrase de l\'historique dit l\'heure, le mode et la consigne', () {
    expect(timerWhy(_timer()), 'programmation 17:30 : marche en chaud à 21,0 °C');
    expect(timerWhy(_timer(pOn: false)), 'programmation 17:30 : arrêt');
    expect(
      timerWhy(_timer(pMode: DaikinMode.dry, pSetpoint: null)),
      'programmation 17:30 : marche en sec',
    );
    expect(timerWhy(_timer(pMode: DaikinMode.fan, pSetpoint: null)), contains('ventilation'));
    expect(timerWhy(_timer(pMode: DaikinMode.cool)), contains('froid'));
    expect(timerWhy(_timer(pMode: DaikinMode.auto)), contains('auto'));
  });

  test('les programmations à venir aujourd\'hui sont triées et respectent le jour', () {
    final vLate = _timer(pMinute: 22 * 60);
    final vEarly = _timer(pMinute: 18 * 60);
    final vTuesday = _timer(pDays: {2}, pMinute: 19 * 60);
    final vPast = _timer(pMinute: 6 * 60);

    final vNext = upcomingTimers([vLate, vTuesday, vEarly, vPast], DateTime(2026, 12, 7, 12));

    expect(vNext.map((pTimer) => pTimer.minute), [18 * 60, 22 * 60]);
    expect(upcomingTimers([vEarly], DateTime(2026, 12, 7, 18)), isEmpty);
  });
}
