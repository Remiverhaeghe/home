import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/regulated_tariff.dart';

void main() {
  test('l\'option Base n\'a pas d\'heures creuses', () {
    final vBase = regulatedTariffs.first;

    expect(vBase.offPeakPrice, isNull);
    expect(vBase.offPeakFrom, isNull);
    expect(vBase.offPeakTo, isNull);
  });

  test('l\'option heures creuses a une plage qui passe minuit et un prix creux moins cher', () {
    final vOffPeak = regulatedTariffs.last;

    expect(vOffPeak.offPeakFrom, 22);
    expect(vOffPeak.offPeakTo, 6);
    expect(vOffPeak.offPeakPrice, lessThan(vOffPeak.pricePerKwh));
  });

  test('chaque tarif a un nom, un prix et un abonnement positifs, et le barème une date', () {
    for (final vTariff in regulatedTariffs) {
      expect(vTariff.name, isNotEmpty);
      expect(vTariff.pricePerKwh, greaterThan(0));
      expect(vTariff.monthlyFee, greaterThan(0));
    }
    expect(regulatedTariffDate, isNotEmpty);
  });
}
