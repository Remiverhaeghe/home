import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/reading.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/ui/air_metrics_section.dart';
import 'package:home/ui/reference_calibration_section.dart';

import '../support/localized.dart';

final _now = DateTime(2026, 12, 10, 12);

Reading _at(DateTime pAt, double pTemp, double pHumidity) =>
    Reading(at: pAt, temp: pTemp, humidity: pHumidity);

void main() {
  Future<void> show(WidgetTester pTester, List<Reading> pReadings) => pTester.pumpWidget(
    localized(
      Scaffold(
        body: SingleChildScrollView(
          child: AirMetricsSection(readings: pReadings, now: _now),
        ),
      ),
    ),
  );

  testWidgets('sans relevé, la section n\'apparaît pas', (pTester) async {
    await show(pTester, const []);

    expect(find.byKey(const Key('air-band')), findsNothing);
  });

  testWidgets('le dernier relevé donne la tranche, le point de rosée et l\'humidité absolue', (
    pTester,
  ) async {
    await show(pTester, [_at(_now.subtract(const Duration(minutes: 5)), 20, 50)]);

    expect(pTester.widget<Text>(find.byKey(const Key('air-band'))).data, 'Confort');
    expect(pTester.widget<Text>(find.byKey(const Key('air-dew-point'))).data, '9,3 °C');
    expect(pTester.widget<Text>(find.byKey(const Key('air-absolute'))).data, '8,6 g/m³');
    expect(find.byKey(const Key('air-cycles')), findsNothing);
    expect(find.byKey(const Key('air-missing')), findsNothing);
  });

  testWidgets('une humidité très haute est dite', (pTester) async {
    await show(pTester, [_at(_now.subtract(const Duration(minutes: 5)), 20, 75)]);

    expect(pTester.widget<Text>(find.byKey(const Key('air-band'))).data, 'Très humide');
  });

  testWidgets('des jours sans relevé et des cycles sont comptés', (pTester) async {
    final vReadings = [
      _at(DateTime(2026, 12, 6, 9), 20, 50),
      for (var vIndex = 0; vIndex < 8; vIndex++)
        _at(
          _now.subtract(Duration(minutes: (8 - vIndex) * 20)),
          [18.0, 19.0, 20.0, 19.0, 18.0, 19.0, 20.0, 19.0][vIndex],
          50,
        ),
    ];

    await show(pTester, vReadings);

    expect(pTester.widget<Text>(find.byKey(const Key('air-cycles'))).data, '2');
    expect(pTester.widget<Text>(find.byKey(const Key('air-missing'))).data, '3');
  });

  group('étalonnage sur un thermomètre de référence', () {
    late HouseController vHouse;

    Future<void> open(WidgetTester pTester, List<Sensor> pSensors) async {
      vHouse = HouseController(MemoryHouseStore());
      await vHouse.load();
      await pTester.pumpWidget(
        localized(
          Scaffold(
            body: SingleChildScrollView(
              child: ReferenceCalibrationSection(sensors: pSensors, house: vHouse),
            ),
          ),
        ),
      );
    }

    final vSensor = Sensor(name: 'S1', readings: [_at(_now, 20.4, 50)]);

    testWidgets('un décalage est conseillé puis appliqué au capteur', (pTester) async {
      await open(pTester, [vSensor]);

      await pTester.enterText(find.byKey(const Key('ref-calib-field')), '19,8');
      await pTester.pump();
      expect(find.textContaining('Décalage conseillé pour ce capteur'), findsOneWidget);
      expect(find.textContaining('0,6 °C'), findsOneWidget);

      await pTester.tap(find.byKey(const Key('ref-calib-apply')));
      await pTester.pump();

      expect(vHouse.house.placeOf('S1').offset, -0.6);
      expect(find.byKey(const Key('ref-calib-applied')), findsOneWidget);
    });

    testWidgets('le même relevé : rien à recaler', (pTester) async {
      await open(pTester, [vSensor]);

      await pTester.enterText(find.byKey(const Key('ref-calib-field')), '20,4');
      await pTester.pump();

      expect(find.byKey(const Key('ref-calib-same')), findsOneWidget);
      expect(find.byKey(const Key('ref-calib-apply')), findsNothing);
    });

    testWidgets('un écart énorme n\'est pas proposé', (pTester) async {
      await open(pTester, [vSensor]);

      await pTester.enterText(find.byKey(const Key('ref-calib-field')), '45');
      await pTester.pump();

      expect(find.byKey(const Key('ref-calib-too-big')), findsOneWidget);
      expect(find.byKey(const Key('ref-calib-apply')), findsNothing);
    });

    testWidgets('un texte qui n\'est pas un nombre efface le conseil', (pTester) async {
      await open(pTester, [vSensor]);
      await pTester.enterText(find.byKey(const Key('ref-calib-field')), '19,8');
      await pTester.pump();

      await pTester.enterText(find.byKey(const Key('ref-calib-field')), 'abc');
      await pTester.pump();

      expect(find.byKey(const Key('ref-calib-advice')), findsNothing);
    });

    testWidgets('sans capteur relevé, la section le dit', (pTester) async {
      await open(pTester, const [Sensor(name: 'vide')]);

      expect(find.byKey(const Key('ref-calib-none')), findsOneWidget);
    });
  });
}
