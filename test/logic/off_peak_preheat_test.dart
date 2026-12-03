import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/off_peak_preheat.dart';

void main() {
  const vNight = OffPeak(startHour: 22, endHour: 6);
  const vLead = Duration(minutes: 45);

  test('chauffer avant la fin de la plage quand le départ la suit de moins d\'une heure', () {
    expect(
      vNight.preheatStart(DateTime(2026, 12, 7, 6, 40), vLead),
      DateTime(2026, 12, 7, 5, 15),
    );
    expect(vNight.preheatStart(DateTime(2026, 12, 7, 7), vLead), DateTime(2026, 12, 7, 5, 15));
  });

  test('pas de changement quand la plage finit trop tôt, ou pas avant le départ', () {
    expect(vNight.preheatStart(DateTime(2026, 12, 7, 8), vLead), DateTime(2026, 12, 7, 8));
    expect(vNight.preheatStart(DateTime(2026, 12, 7, 6), vLead), DateTime(2026, 12, 7, 6));
    expect(vNight.preheatStart(DateTime(2026, 12, 7, 5), vLead), DateTime(2026, 12, 7, 5));
  });

  test('la fin de plage de la veille compte juste après minuit', () {
    const vLate = OffPeak(startHour: 20, endHour: 23);
    expect(vLate.lastEndAtOrBefore(DateTime(2026, 12, 7, 0, 10)), DateTime(2026, 12, 6, 23));
    expect(vLate.preheatStart(DateTime(2026, 12, 6, 23, 30), vLead), DateTime(2026, 12, 6, 22, 15));
  });
}
