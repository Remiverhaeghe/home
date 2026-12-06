import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/units.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/reading.dart';

final _now = DateTime(2026, 12, 7, 14);

Sensor _sensor(String pName, double pTemp, double pHumidity, {Duration pAge = Duration.zero}) =>
    Sensor(
      name: pName,
      readings: [Reading(at: _now.subtract(pAge), temp: pTemp, humidity: pHumidity)],
    );

void main() {
  group('alertes', () {
    test('un capteur normal n\'alerte pas', () {
      expect(evaluateAlerts([_sensor('A', 20, 50)], _now), isEmpty);
    });

    test('une chute qui dure plus de 30 minutes alerte « fenêtre restée ouverte »', () {
      final vSensor = Sensor(
        name: 'Chambre',
        readings: [
          for (final (vMinutes, vTemp) in [
            (70, 20.0),
            (60, 20.0),
            (50, 18.0),
            (30, 17.5),
            (0, 17.0),
          ])
            Reading(
              at: _now.subtract(Duration(minutes: vMinutes)),
              temp: vTemp,
              humidity: 50,
            ),
        ],
      );

      final vKinds = evaluateAlerts([vSensor], _now).map((pAlert) => pAlert.kind);

      expect(vKinds, contains(AlertKind.windowLeftOpen));
      expect(
        evaluateAlerts([vSensor], _now, pOutdoor: {'Chambre'}).map((pAlert) => pAlert.kind),
        isNot(contains(AlertKind.windowLeftOpen)),
      );
      expect(defaultAlertLevel(AlertKind.windowLeftOpen), AlertLevel.important);
    });

    test('une température revenue à la normale n\'alerte plus', () {
      final vSensor = Sensor(
        name: 'Chambre',
        readings: [
          for (final (vMinutes, vTemp) in [
            (70, 20.0),
            (60, 18.0),
            (30, 17.5),
            (10, 19.8),
            (0, 20.0),
          ])
            Reading(
              at: _now.subtract(Duration(minutes: vMinutes)),
              temp: vTemp,
              humidity: 50,
            ),
        ],
      );

      expect(
        evaluateAlerts([vSensor], _now).map((pAlert) => pAlert.kind),
        isNot(contains(AlertKind.windowLeftOpen)),
      );
    });

    test('le gel alerte sous le seuil', () {
      final vAlerts = evaluateAlerts([_sensor('A', 4.9, 50), _sensor('B', 5, 50)], _now);

      expect(vAlerts, hasLength(1));
      expect(vAlerts.single.kind, AlertKind.frost);
      expect(vAlerts.single.value, 4.9);
      expect(vAlerts.single.sensorName, 'A');
    });

    test('l\'humidité alerte au-dessus du seuil', () {
      final vAlerts = evaluateAlerts([_sensor('A', 20, 70.1), _sensor('B', 20, 70)], _now);

      expect(vAlerts, hasLength(1));
      expect(vAlerts.single.kind, AlertKind.humidity);
      expect(vAlerts.single.value, 70.1);
    });

    test('le seuil d\'humidité est réglable', () {
      final vSensors = [_sensor('A', 20, 66), _sensor('B', 20, 60)];

      expect(evaluateAlerts(vSensors, _now), isEmpty);
      expect(evaluateAlerts(vSensors, _now, pHumidityLevel: 62).single.sensorName, 'A');
    });

    test('gel et humidité peuvent s\'ajouter sur le même capteur', () {
      final vAlerts = evaluateAlerts([_sensor('A', 3, 90)], _now);

      expect(vAlerts.map((pAlert) => pAlert.kind), [AlertKind.frost, AlertKind.humidity]);
    });

    test('un capteur muet alerte, sans mesure, et masque les autres alertes', () {
      final vAlerts = evaluateAlerts([
        _sensor('A', 3, 90, pAge: silentAfter + const Duration(minutes: 1)),
        _sensor('B', 20, 50, pAge: silentAfter),
      ], _now);

      expect(vAlerts, hasLength(1));
      expect(vAlerts.single.kind, AlertKind.silent);
      expect(vAlerts.single.value, isNull);
    });

    test('seuls les capteurs suivis en arrière-plan peuvent être muets', () {
      final vSensors = [
        _sensor('A', 20, 50, pAge: const Duration(hours: 5)),
        _sensor('B', 20, 50, pAge: const Duration(hours: 5)),
      ];

      expect(evaluateAlerts(vSensors, _now, pWatched: {'B'}).single.sensorName, 'B');
      expect(evaluateAlerts(vSensors, _now, pWatched: <String>{}), isEmpty);
      expect(evaluateAlerts(vSensors, _now), hasLength(2));
    });

    test('un capteur muet non suivi ne signale pas non plus de gel ancien', () {
      final vSensors = [_sensor('A', 1, 90, pAge: const Duration(hours: 5))];

      expect(evaluateAlerts(vSensors, _now, pWatched: <String>{}), isEmpty);
    });

    test('un capteur qui n\'a jamais parlé n\'alerte pas', () {
      expect(evaluateAlerts(const [Sensor(name: 'A')], _now), isEmpty);
    });
  });

  group('alertes nouvelles', () {
    test('seules les alertes pas encore signalées sont gardées', () {
      final vCurrent = evaluateAlerts([_sensor('A', 3, 90)], _now);

      final vFresh = freshAlerts(vCurrent, {'A|frost'});

      expect(vFresh.single.kind, AlertKind.humidity);
      expect(vCurrent.first.key, 'A|frost');
      expect(freshAlerts(vCurrent, {}), hasLength(2));
    });
  });

  group('phrase de notification', () {
    test('aucune alerte, aucune phrase', () {
      expect(alertSummary(const []), '');
      expect(
        alertSummary(const [
          SensorAlert(sensorName: 'Cave', kind: AlertKind.frost, value: 2),
        ], pUnits: Units(temperature: TemperatureUnit.fahrenheit)),
        'Gel : Cave (35,6 °F)',
      );
    });

    test('gel, humidité et capteur muet, séparés par des points médians', () {
      final vText = alertSummary(const [
        SensorAlert(sensorName: 'Salon', kind: AlertKind.frost, value: 3),
        SensorAlert(sensorName: 'Bain', kind: AlertKind.humidity, value: 74.4),
        SensorAlert(sensorName: 'Cave', kind: AlertKind.silent),
      ]);

      expect(vText, 'Gel : Salon (3,0 °C) · Humidité : Bain (74 %) · Capteur muet : Cave');
    });

    test('une alerte sans mesure ne casse pas la phrase', () {
      expect(
        alertSummary(const [SensorAlert(sensorName: 'A', kind: AlertKind.frost)]),
        'Gel : A (0,0 °C)',
      );
      expect(
        alertSummary(const [SensorAlert(sensorName: 'A', kind: AlertKind.humidity)]),
        'Humidité : A (0 %)',
      );
    });
  });

  group('capteur figé', () {
    List<Reading> steady(
      int pCount,
      Duration pStep, {
      double pTemp = 20,
      double pHumidity = 50,
    }) => [
      for (var vIndex = 0; vIndex < pCount; vIndex++)
        Reading(at: _now.subtract(pStep * (pCount - 1 - vIndex)), temp: pTemp, humidity: pHumidity),
    ];

    test('des valeurs identiques depuis six heures alertent', () {
      final vReadings = steady(13, const Duration(minutes: 30));

      expect(isStuck(vReadings), isTrue);
      expect(
        evaluateAlerts([Sensor(name: 'A', readings: vReadings)], _now).single.kind,
        AlertKind.stuck,
      );
    });

    test('moins de six heures, ou moins de douze relevés, n\'alertent pas', () {
      expect(isStuck(steady(13, const Duration(minutes: 20))), isFalse);
      expect(isStuck(steady(11, const Duration(hours: 1))), isFalse);
      expect(isStuck(const []), isFalse);
    });

    test('une valeur qui change redémarre le compte', () {
      final vReadings = [
        ...steady(12, const Duration(minutes: 40)),
        Reading(at: _now, temp: 20.1, humidity: 50),
      ];

      expect(isStuck(vReadings), isFalse);
    });

    test('un capteur muet n\'est pas dit figé en plus', () {
      final vOld = [
        for (var vIndex = 0; vIndex < 13; vIndex++)
          Reading(at: _now.subtract(Duration(hours: 5 + 13 - vIndex)), temp: 20, humidity: 50),
      ];

      expect(
        evaluateAlerts([Sensor(name: 'A', readings: vOld)], _now).map((pAlert) => pAlert.kind),
        [AlertKind.silent],
      );
    });

    test('la phrase de notification le nomme', () {
      expect(
        alertSummary(const [SensorAlert(sensorName: 'Cave', kind: AlertKind.stuck)]),
        'Capteur figé : Cave',
      );
    });
  });

  group('aération', () {
    List<Reading> humidities(List<(int, double)> pPoints) => [
      for (final vPoint in pPoints)
        Reading(
          at: _now.subtract(Duration(minutes: vPoint.$1)),
          temp: 20,
          humidity: vPoint.$2,
        ),
    ];

    test('une humidité qui monte de 12 points ou plus en une demi-heure conseille d\'aérer', () {
      final vReadings = humidities([(30, 50), (20, 55), (10, 62), (0, 68)]);

      expect(isRisingFast(vReadings), isTrue);
      final vAlert = evaluateAlerts([Sensor(name: 'Bain', readings: vReadings)], _now).single;
      expect(vAlert.kind, AlertKind.ventilate);
      expect(vAlert.value, 68);
      expect(alertSummary([vAlert]), 'Aérer : Bain');
    });

    test('une montée lente, un air encore sec ou des relevés trop rapprochés ne disent rien', () {
      expect(isRisingFast(humidities([(30, 60), (20, 62), (10, 64), (0, 66)])), isFalse);
      expect(isRisingFast(humidities([(30, 40), (0, 55)])), isFalse);
      expect(isRisingFast(humidities([(5, 50), (0, 68)])), isFalse);
      expect(isRisingFast(humidities([(0, 68)])), isFalse);
      expect(isRisingFast(const []), isFalse);
    });

    test('un relevé plus vieux que la fenêtre n\'entre pas dans le calcul', () {
      expect(isRisingFast(humidities([(60, 45), (10, 62), (0, 64)])), isFalse);
    });

    test('un capteur placé dehors n\'est pas concerné', () {
      final vSensors = [
        Sensor(name: 'Jardin', readings: humidities([(30, 50), (0, 70.5)])),
      ];

      expect(evaluateAlerts(vSensors, _now, pOutdoor: {'Jardin'}).map((pAlert) => pAlert.kind), [
        AlertKind.humidity,
      ]);
      expect(
        evaluateAlerts(vSensors, _now).map((pAlert) => pAlert.kind),
        containsAll([AlertKind.ventilate, AlertKind.humidity]),
      );
    });
  });

  test('un capteur nommé est cité par son nom, sans changer la clé de l\'alerte', () {
    const vAlert = SensorAlert(sensorName: 'TP357S (5D8A)', kind: AlertKind.silent);
    final vNamed = vAlert.withLabel('Chambre des enfants');

    expect(alertSummary([vNamed]), 'Capteur muet : Chambre des enfants');
    expect(alertSummary([vAlert]), 'Capteur muet : TP357S (5D8A)');
    expect(vNamed.key, vAlert.key);
  });

  group('moisissure', () {
    test('une pièce restée plus de 24 h dans l\'air humide alerte « moisissure »', () {
      final vSensor = Sensor(
        name: 'Salle de bain',
        readings: [
          for (var vHour = 60; vHour >= 0; vHour--)
            Reading(at: _now.subtract(Duration(hours: vHour)), temp: 20, humidity: 75),
        ],
      );
      final vMold = evaluateAlerts([
        vSensor,
      ], _now).where((vAlert) => vAlert.kind == AlertKind.mold);
      expect(vMold, hasLength(1));
      expect(vMold.single.value, greaterThanOrEqualTo(24));
      expect(defaultAlertLevel(AlertKind.mold), AlertLevel.info);
    });

    test('pas d\'alerte moisissure si la pièce a séché, trop peu longtemps ou en extérieur', () {
      final vDry = Sensor(
        name: 'A',
        readings: [
          for (var vHour = 60; vHour >= 1; vHour--)
            Reading(at: _now.subtract(Duration(hours: vHour)), temp: 20, humidity: 75),
          Reading(at: _now, temp: 20, humidity: 50),
        ],
      );
      final vShort = Sensor(
        name: 'B',
        readings: [
          for (var vHour = 10; vHour >= 0; vHour--)
            Reading(at: _now.subtract(Duration(hours: vHour)), temp: 20, humidity: 75),
        ],
      );
      expect(moldHoursOf(vDry.readings, _now, 70), isNull);
      expect(moldHoursOf(vShort.readings, _now, 70), isNull);
      expect(moldHoursOf(const [], _now, 70), isNull);
      final vOut = Sensor(
        name: 'Dehors',
        readings: [
          for (var vHour = 60; vHour >= 0; vHour--)
            Reading(at: _now.subtract(Duration(hours: vHour)), temp: 10, humidity: 90),
        ],
      );
      expect(
        evaluateAlerts(
          [vOut],
          _now,
          pOutdoor: {'Dehors'},
        ).where((vAlert) => vAlert.kind == AlertKind.mold),
        isEmpty,
      );
    });
  });

  group('capteur muet signalé une seule fois par demi-journée', () {
    const vSilent = SensorAlert(sensorName: 'Bureau', kind: AlertKind.silent);
    const vFrost = SensorAlert(sensorName: 'Bureau', kind: AlertKind.frost, value: 1);
    final vNow = DateTime(2026, 12, 4, 9);

    test('le premier silence passe, le retour du silence juste après non', () {
      final vSince = <String, DateTime>{};

      expect(withoutRepeatedSilent([vSilent], vSince, vNow), [vSilent]);
      expect(withoutRepeatedSilent([vSilent], vSince, vNow.add(const Duration(hours: 2))), isEmpty);
    });

    test('après le délai, le capteur est signalé de nouveau', () {
      final vSince = {'Bureau': vNow};

      expect(withoutRepeatedSilent([vSilent], vSince, vNow.add(silentRenotifyAfter)), [vSilent]);
    });

    test('un autre capteur, ou une autre alerte, passe toujours', () {
      final vSince = {'Bureau': vNow};
      const vOther = SensorAlert(sensorName: 'Chambre', kind: AlertKind.silent);

      expect(withoutRepeatedSilent([vOther, vFrost], vSince, vNow), [vOther, vFrost]);
    });
  });

  group('regroupement des alertes de même cause', () {
    SensorAlert silent(String pName) => SensorAlert(sensorName: pName, kind: AlertKind.silent);

    test('trois capteurs muets deviennent une seule alerte', () {
      final vGrouped = groupAlerts([silent('A'), silent('B'), silent('C')]);

      expect(vGrouped, hasLength(1));
      expect(vGrouped.single.kind, AlertKind.silent);
      expect(vGrouped.single.count, 3);
      expect(alertSummary(vGrouped), '3 capteurs muets');
    });

    test('deux capteurs muets restent deux alertes', () {
      final vGrouped = groupAlerts([silent('A'), silent('B')]);

      expect(vGrouped.map((pAlert) => pAlert.sensorName), ['A', 'B']);
      expect(vGrouped.every((pAlert) => pAlert.count == 1), isTrue);
    });

    test('le gel et l\u2019humidité ne sont jamais réunis, et l\u2019ordre est gardé', () {
      const vFrost = SensorAlert(sensorName: 'Cave', kind: AlertKind.frost, value: 1);
      const vHumid = SensorAlert(sensorName: 'Bain', kind: AlertKind.humidity, value: 80);
      final vGrouped = groupAlerts([
        vFrost,
        silent('A'),
        vHumid,
        silent('B'),
        silent('C'),
        silent('D'),
      ]);

      expect(vGrouped.map((pAlert) => pAlert.kind), [
        AlertKind.frost,
        AlertKind.silent,
        AlertKind.humidity,
      ]);
      expect(vGrouped[1].count, 4);
    });

    test('chaque sorte est comptée à part, et des clims injoignables se réunissent', () {
      const vStuck = [
        SensorAlert(sensorName: 'A', kind: AlertKind.stuck),
        SensorAlert(sensorName: 'B', kind: AlertKind.stuck),
      ];
      const vAcs = [
        SensorAlert(sensorName: 'Salon', kind: AlertKind.acUnreachable),
        SensorAlert(sensorName: 'Cuisine', kind: AlertKind.acUnreachable),
        SensorAlert(sensorName: 'Chambre', kind: AlertKind.acUnreachable),
      ];
      final vGrouped = groupAlerts([...vStuck, ...vAcs, silent('X'), silent('Y')]);

      expect(vGrouped, hasLength(5));
      expect(vGrouped.where((pAlert) => pAlert.kind == AlertKind.acUnreachable).single.count, 3);
      expect(alertSummary([vGrouped.last]), 'Capteur muet : Y');
    });

    test('le seuil est réglable et le nom donné suit l\u2019alerte', () {
      expect(groupAlerts([silent('A'), silent('B')], pFrom: 2).single.count, 2);
      expect(
        const SensorAlert(sensorName: 'A', kind: AlertKind.silent, count: 4).withLabel('x').count,
        4,
      );
    });
  });

  test('une ouverture restée ouverte pendant l\'absence est une alerte importante', () {
    const vAlert = SensorAlert(sensorName: 'Velux salon', kind: AlertKind.relayOpenAway);

    expect(alertSummary(const [vAlert]), 'Ouvert pendant l\'absence : Velux salon');
    expect(alertLevel(AlertKind.relayOpenAway), AlertLevel.important);
  });
}
