import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta.dart';

Map<String, dynamic> _point({
  String embedded = 'climateControl',
  String on = 'on',
  String mode = 'heating',
  Object? name = 'Salon',
}) => {
  'embeddedId': embedded,
  'managementPointType': 'climateControl',
  'name': {'value': name},
  'onOffMode': {'value': on},
  'operationMode': {'value': mode},
  'temperatureControl': {
    'value': {
      'operationModes': {
        mode: {
          'setpoints': {
            'roomTemperature': {
              'value': 21.5,
              'minValue': 18,
              'maxValue': 30,
              'stepValue': 0.5,
            },
          },
        },
      },
    },
  },
  'sensoryData': {
    'value': {
      'roomTemperature': {'value': 20.5},
      'outdoorTemperature': {'value': 7},
    },
  },
};

String _body(List<Map<String, dynamic>> pPoints, {Object? pCloud = true}) => jsonEncode([
  {
    'id': 'dev-1',
    'deviceModel': 'Altherma',
    'isCloudConnectionUp': {'value': pCloud},
    'managementPoints': pPoints,
  },
]);

void main() {
  test('unité de climatisation lue en entier', () {
    final vClims = parseOnectaDevices(_body([_point()]));
    expect(vClims, hasLength(1));
    final vClim = vClims.single;
    expect(vClim.name, 'Salon');
    expect(vClim.on, isTrue);
    expect(vClim.mode, OnectaMode.heating);
    expect(vClim.setpoint, 21.5);
    expect(vClim.minSetpoint, 18);
    expect(vClim.maxSetpoint, 30);
    expect(vClim.roomTemp, 20.5);
    expect(vClim.outdoorTemp, 7);
    expect(vClim.online, isTrue);
    expect(vClim.key, 'dev-1/climateControl');
  });

  test('sec et ventilation : pas de consigne', () {
    final vClim = parseOnectaDevices(_body([_point(mode: 'dry')])).single;
    expect(vClim.setpoint, isNull);
    expect(OnectaMode.dry.hasSetpoint, isFalse);
    expect(OnectaMode.auto.hasSetpoint, isTrue);
  });

  test('nom de repli : modèle puis identifiant', () {
    expect(parseOnectaDevices(_body([_point(name: '')])).single.name, 'Altherma');
    final vNoModel = jsonEncode([
      {
        'id': 'd',
        'managementPoints': [_point(name: null)],
      },
    ]);
    expect(parseOnectaDevices(vNoModel).single.name, 'climateControl');
  });

  test('module hors ligne', () {
    expect(parseOnectaDevices(_body([_point()], pCloud: false)).single.online, isFalse);
  });

  test('éléments illisibles ignorés un à un', () {
    final vOther = _point()..['managementPointType'] = 'gateway';
    final vNoState = _point()..remove('onOffMode');
    final vNoEmbedded = _point()..remove('embeddedId');
    expect(parseOnectaDevices(_body([vOther, vNoState, vNoEmbedded, _point()])), hasLength(1));
    expect(parseOnectaDevices('pas du json'), isEmpty);
    expect(parseOnectaDevices('{}'), isEmpty);
    expect(parseOnectaDevices('[1,{"id":"x"},{"id":"","managementPoints":[]}]'), isEmpty);
  });

  test('modes inconnus', () {
    expect(onectaModeOf('cooling'), OnectaMode.cooling);
    expect(onectaModeOf('autre'), isNull);
    expect(parseOnectaDevices(_body([_point(mode: 'autre')])).single.mode, isNull);
  });

  group('commandes', () {
    final vClim = parseOnectaDevices(_body([_point()])).single;

    test('marche et mode', () {
      expect(onectaPower(pOn: true).body, {'value': 'on'});
      expect(onectaPower(pOn: false).body, {'value': 'off'});
      expect(onectaModeCommand(OnectaMode.cooling).body, {'value': 'cooling'});
      expect(onectaModeCommand(OnectaMode.cooling).characteristic, 'operationMode');
    });

    test('consigne ramenée au pas et aux bornes', () {
      expect(snapSetpoint(vClim, 21.3), 21.5);
      expect(snapSetpoint(vClim, 5), 18);
      expect(snapSetpoint(vClim, 99), 30);
      final vCommand = onectaSetpointCommand(vClim, OnectaMode.heating, 22.2)!;
      expect(vCommand.characteristic, 'temperatureControl');
      expect(vCommand.body['value'], 22.0);
      expect(vCommand.body['path'], '/operationModes/heating/setpoints/roomTemperature');
    });

    test('pas de consigne pour sec, ni pour une valeur absurde', () {
      expect(onectaSetpointCommand(vClim, OnectaMode.dry, 20), isNull);
      expect(onectaSetpointCommand(vClim, OnectaMode.heating, double.nan), isNull);
    });

    test('adresse encodée', () {
      final vOdd = vClim.copyWith();
      final vPath = onectaCommandPath(vOdd, onectaPower(pOn: true));
      expect(
        vPath,
        '/gateway-devices/dev-1/management-points/climateControl/characteristics/onOffMode',
      );
    });

    test('copyWith garde le reste', () {
      final vNext = vClim.copyWith(on: false, setpoint: 19);
      expect(vNext.on, isFalse);
      expect(vNext.setpoint, 19);
      expect(vNext.name, 'Salon');
      expect(vNext.mode, OnectaMode.heating);
    });
  });
}
