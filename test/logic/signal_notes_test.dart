import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/signal_notes.dart';

void main() {
  final vNow = DateTime(2026, 12, 12, 23);

  test('un relevé trop proche du précédent est ignoré', () {
    final vFirst = addSignalSample(const [], (at: vNow, rssi: -60));
    final vSecond = addSignalSample(vFirst, (at: vNow.add(const Duration(minutes: 3)), rssi: -61));
    final vThird = addSignalSample(vFirst, (at: vNow.add(const Duration(minutes: 12)), rssi: -62));

    expect(identical(vSecond, vFirst), isTrue);
    expect(vThird.length, 2);
  });

  test('les relevés de plus de 7 jours sont retirés et le nombre est plafonné', () {
    final vOld = [(at: vNow.subtract(const Duration(days: 8)), rssi: -50)];
    final vNew = addSignalSample(vOld, (at: vNow, rssi: -55));

    expect(vNew.map((pSample) => pSample.rssi), [-55]);

    final vMany = [
      for (var vIndex = 0; vIndex < signalMaxSamples; vIndex++)
        (at: vNow.subtract(Duration(minutes: 10 * (signalMaxSamples - vIndex))), rssi: -70),
    ];
    final vCapped = addSignalSample(vMany, (at: vNow, rssi: -71));

    expect(vCapped.length, signalMaxSamples);
    expect(vCapped.last.rssi, -71);
  });

  test('le résumé donne la médiane, la qualité et les heures où le capteur a été vu', () {
    final vSamples = [
      (at: vNow.subtract(const Duration(hours: 30)), rssi: -95),
      (at: vNow.subtract(const Duration(hours: 5, minutes: 30)), rssi: -80),
      (at: vNow.subtract(const Duration(hours: 5, minutes: 10)), rssi: -82),
      (at: vNow.subtract(const Duration(hours: 1)), rssi: -84),
    ];

    final vSummary = summarizeSignal(vSamples, vNow);

    expect(vSummary.samples, 3);
    expect(vSummary.medianRssi, -82);
    expect(vSummary.quality, SignalQuality.fair);
    expect(vSummary.hoursSeen, 2);
  });

  test('les seuils de qualité sont à -75 et -88 dBm', () {
    SignalQuality? quality(int pRssi) => summarizeSignal([(at: vNow, rssi: pRssi)], vNow).quality;

    expect(quality(-75), SignalQuality.good);
    expect(quality(-76), SignalQuality.fair);
    expect(quality(-88), SignalQuality.fair);
    expect(quality(-89), SignalQuality.weak);
  });

  test('sans relevé récent, rien n\'est dit', () {
    final vSummary = summarizeSignal([
      (at: vNow.subtract(const Duration(days: 3)), rssi: -70),
    ], vNow);

    expect(vSummary.quality, isNull);
    expect(vSummary.medianRssi, isNull);
    expect(vSummary.hoursSeen, 0);
  });

  test('le fichier se relit, et un fichier abîmé donne une liste vide', () {
    final vNotes = {
      'A': [(at: vNow, rssi: -70)],
    };

    expect(parseSignalNotes(signalNotesJson(vNotes)), vNotes);
    expect(parseSignalNotes('pas du json'), isEmpty);
    expect(parseSignalNotes('[1,2]'), isEmpty);
    expect(parseSignalNotes('{"A":[["x",1],["2026-12-12T23:00:00",-70],"?"]}')['A']!.length, 1);
  });

  List<SignalSample> days(List<int> pRssi) => [
    for (var vDay = 0; vDay < pRssi.length; vDay++)
      (at: vNow.subtract(Duration(days: vDay, hours: 1)), rssi: pRssi[vDay]),
  ];

  test('une médiane par jour sur sept jours, vide quand rien n\'a été vu', () {
    final vMedians = signalDailyMedians(days([-60, -72, -75]), vNow);

    expect(vMedians, [-60, -72, -75, null, null, null, null]);
    expect(signalDailyMedians(const [], vNow), everyElement(isNull));
  });

  test('un relais est conseillé après trois jours à la limite, pas pour un creux passager', () {
    expect(signalNeedsRelay(days([-60, -72, -73, -71, -60]), vNow), isTrue);
    expect(signalNeedsRelay(days([-60, -80, -60, -60]), vNow), isFalse);
    expect(signalNeedsRelay(const [], vNow), isFalse);
  });

  test('les signaux les plus faibles passent devant, ceux sans signal ferment la liste', () {
    final vRows = [
      (name: 'B', rssi: -60),
      (name: 'A', rssi: null),
      (name: 'C', rssi: -80),
      (name: 'D', rssi: -60),
    ]..sort(compareSignal);

    expect(vRows.map((pRow) => pRow.name), ['C', 'B', 'D', 'A']);
  });
}
