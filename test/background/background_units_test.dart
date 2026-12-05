import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/background/background_units.dart';
import 'package:home/logic/appearance.dart';
import 'package:home/logic/units.dart';
import 'package:home/storage/appearance_store.dart';

void main() {
  late Directory vDir;

  setUp(() => vDir = Directory.systemTemp.createTempSync('unites'));
  tearDown(() => vDir.deleteSync(recursive: true));

  test('sans fichier d\'apparence, °C et 24 h', () async {
    final vUnits = await backgroundUnits(vDir);

    expect(vUnits.temperature, TemperatureUnit.celsius);
    expect(vUnits.clock12h, isFalse);
  });

  test('les unités et la langue choisies sont relues du fichier', () async {
    await FileAppearanceStore(File('${vDir.path}/apparence.json')).save(
      const AppearanceSettings(
        temperatureUnit: TemperatureUnit.fahrenheit,
        clock12h: true,
        language: AppLanguage.english,
      ),
    );

    final vUnits = await backgroundUnits(vDir);

    expect(vUnits.temperature, TemperatureUnit.fahrenheit);
    expect(vUnits.clock12h, isTrue);
    expect(vUnits.temp(21.5), '70.7 °F');
  });
}
