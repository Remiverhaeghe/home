import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/read_health.dart';
import 'package:home/logic/signal_notes.dart';
import 'package:home/logic/silent_cause.dart';
import 'package:home/logic/tp357.dart';

SignalSummary _signal(SignalQuality? pQuality, {int pSamples = 5}) =>
    (medianRssi: pQuality == null ? null : -70, quality: pQuality, hoursSeen: 3, samples: pSamples);

void main() {
  test('une bonne liaison, ou pas encore jugée, n\'a pas de cause', () {
    expect(
      silentCause(pLink: LinkQuality.good, pSignal: _signal(SignalQuality.weak), pBattery: null),
      isNull,
    );
    expect(silentCause(pLink: null, pSignal: _signal(null, pSamples: 0), pBattery: null), isNull);
  });

  test('une pile faible passe avant le signal', () {
    expect(
      silentCause(
        pLink: LinkQuality.lost,
        pSignal: _signal(SignalQuality.weak),
        pBattery: Tp357Battery.low,
      ),
      SilentCause.lowBattery,
    );
  });

  test('aucun signal vu depuis 24 heures : capteur trop loin ou éteint', () {
    expect(
      silentCause(
        pLink: LinkQuality.lost,
        pSignal: _signal(null, pSamples: 0),
        pBattery: Tp357Battery.full,
      ),
      SilentCause.notSeen,
    );
  });

  test('un signal faible désigne l\'éloignement', () {
    expect(
      silentCause(
        pLink: LinkQuality.fragile,
        pSignal: _signal(SignalQuality.weak),
        pBattery: Tp357Battery.full,
      ),
      SilentCause.weakSignal,
    );
  });

  test('un bon signal et une pile pleine renvoient au téléphone', () {
    expect(
      silentCause(
        pLink: LinkQuality.fragile,
        pSignal: _signal(SignalQuality.good),
        pBattery: Tp357Battery.full,
      ),
      SilentCause.phone,
    );
  });
}
