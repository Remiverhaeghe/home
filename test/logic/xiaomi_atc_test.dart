import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/xiaomi_atc.dart';

List<int> _frame({
  int pTempHigh = 0x00,
  int pTempLow = 0xE6,
  int pHumidity = 52,
  int pBattery = 87,
}) => [
  0xA4,
  0xC1,
  0x38,
  0x12,
  0x34,
  0x56,
  pTempHigh,
  pTempLow,
  pHumidity,
  pBattery,
  0x0B,
  0xB8,
  0x07,
];

void main() {
  test('une trame donne l\'adresse, la température, l\'humidité et la pile', () {
    final vReading = parseAtcFrame(_frame())!;

    expect(vReading.mac, 'A4:C1:38:12:34:56');
    expect(vReading.temp, 23.0);
    expect(vReading.humidity, 52);
    expect(vReading.batteryPercent, 87);
    expect(vReading.batteryMilliVolts, 3000);
  });

  test('une température négative est signée', () {
    expect(parseAtcFrame(_frame(pTempHigh: 0xFF, pTempLow: 0x9C))!.temp, -10.0);
  });

  test('une trame trop courte ou aux valeurs impossibles est ignorée', () {
    expect(parseAtcFrame(_frame().sublist(0, 12)), isNull);
    expect(parseAtcFrame(const []), isNull);
    expect(parseAtcFrame(_frame(pHumidity: 101)), isNull);
    expect(parseAtcFrame(_frame(pBattery: 101)), isNull);
  });

  test('la pile est faible à 15 % et en dessous', () {
    expect(isAtcBatteryLow(parseAtcFrame(_frame(pBattery: 15))!), isTrue);
    expect(isAtcBatteryLow(parseAtcFrame(_frame(pBattery: 16))!), isFalse);
  });
}
