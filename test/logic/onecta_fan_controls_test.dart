import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_fan_controls.dart';

void main() {
  const vPoint = {
    'fanControl': {
      'value': {
        'operationModes': {
          'cooling': {
            'fanSpeed': {
              'currentMode': {
                'value': 'auto',
                'values': ['auto', 'fixed'],
                'settable': true,
              },
              'modes': {
                'fixed': {
                  'value': 2,
                  'minValue': 1,
                  'maxValue': 5,
                  'stepValue': 1,
                  'settable': true,
                },
              },
            },
            'fanDirection': {
              'horizontal': {
                'currentMode': {
                  'value': 'stop',
                  'values': ['stop', 'swing'],
                  'settable': true,
                },
              },
              'vertical': {
                'currentMode': {'value': 'swing', 'settable': false},
              },
            },
          },
          'dry': {
            'fanSpeed': {
              'currentMode': {'value': 'auto', 'settable': false},
            },
          },
        },
      },
    },
  };

  test('les réglages annoncés sont lus mode par mode', () {
    final vSettings = onectaFanSettings(vPoint);

    final vCooling = vSettings['cooling']!;
    expect(vCooling.speed!.values, ['auto', 'fixed']);
    expect(vCooling.speed!.settable, isTrue);
    expect(vCooling.level!.min, 1);
    expect(vCooling.level!.max, 5);
    expect(vCooling.level!.value, 2);
    expect(vCooling.horizontal!.values, ['stop', 'swing']);
    expect(vCooling.vertical!.settable, isFalse);
    expect(vCooling.any, isTrue);
    expect(vSettings['dry']!.any, isFalse);
  });

  test('sans fanControl lisible, aucun réglage', () {
    expect(onectaFanSettings(null), isEmpty);
    expect(onectaFanSettings({'embeddedId': 'x'}), isEmpty);
    expect(
      onectaFanSettings({
        'fanControl': {'value': 3},
      }),
      isEmpty,
    );
  });

  test('un niveau aux bornes incohérentes est ignoré', () {
    final vSettings = onectaFanSettings({
      'fanControl': {
        'value': {
          'operationModes': {
            'heating': {
              'fanSpeed': {
                'modes': {
                  'fixed': {'value': 3, 'minValue': 5, 'maxValue': 1},
                },
              },
            },
          },
        },
      },
    });

    expect(vSettings, isEmpty);
  });

  test('les commandes visent le bon chemin du mode', () {
    final vSpeed = onectaFanSpeedCommand(OnectaMode.cooling, 'fixed');
    final vLevel = onectaFanLevelCommand(OnectaMode.heating, 4);
    final vHorizontal = onectaFanDirectionCommand(OnectaMode.auto, 'swing', pHorizontal: true);
    final vVertical = onectaFanDirectionCommand(OnectaMode.auto, 'stop', pHorizontal: false);

    expect(vSpeed.characteristic, 'fanControl');
    expect(vSpeed.body, {'value': 'fixed', 'path': '/operationModes/cooling/fanSpeed/currentMode'});
    expect(vLevel.body, {'value': 4, 'path': '/operationModes/heating/fanSpeed/modes/fixed'});
    expect(
      vHorizontal.body['path'],
      '/operationModes/auto/fanDirection/horizontal/currentMode',
    );
    expect(vVertical.body['path'], '/operationModes/auto/fanDirection/vertical/currentMode');
  });

  test('une unité lue garde ses réglages, sans qu\'ils entrent dans son fichier', () {
    final vBody =
        '[{"id":"d1","deviceModel":"Perfera","isCloudConnectionUp":{"value":true},'
        '"managementPoints":[{"embeddedId":"climateControl","managementPointType":"climateControl",'
        '"onOffMode":{"value":"on"},"operationMode":{"value":"cooling"},'
        '"fanControl":{"value":{"operationModes":{"cooling":{"fanSpeed":{"currentMode":'
        '{"value":"quiet","values":["auto","quiet"],"settable":true}}}}}}}]}]';

    final vClim = parseOnectaDevices(vBody).single;

    expect(vClim.fan['cooling']!.speed!.value, 'quiet');
    expect(vClim.toJson().containsKey('fan'), isFalse);
    expect(vClim.copyWith(on: false).fan, vClim.fan);
  });
}
