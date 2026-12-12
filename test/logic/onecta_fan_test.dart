import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_fan.dart';

void main() {
  const vPoint = {
    'embeddedId': 'climateControl',
    'managementPointType': 'climateControl',
    'onOffMode': {'value': 'on'},
    'fanControl': {
      'value': {
        'operationModes': {
          'cooling': {
            'fanSpeed': {
              'currentMode': {
                'value': 'auto',
                'values': ['auto', 'quiet', 'fixed'],
                'settable': true,
              },
              'modes': {
                'fixed': {
                  'value': 3,
                  'minValue': 1,
                  'maxValue': 5,
                  'stepValue': 1,
                  'settable': true,
                },
              },
            },
            'fanDirection': {
              'horizontal': {
                'value': 'stop',
                'values': ['stop', 'swing'],
                'settable': true,
              },
              'vertical': {'value': 'swing', 'settable': false},
            },
          },
        },
      },
    },
  };

  test('le résumé donne chemins, valeurs permises, bornes et droits', () {
    final vText = onectaFanSummary(vPoint)!;

    expect(
      vText,
      contains('cooling/fanSpeed/currentMode (valeur auto, permis auto|quiet|fixed, modifiable)'),
    );
    expect(
      vText,
      contains(
        'cooling/fanSpeed/modes/fixed (valeur 3, minValue 1, maxValue 5, stepValue 1, modifiable)',
      ),
    );
    expect(
      vText,
      contains('cooling/fanDirection/horizontal (valeur stop, permis stop|swing, modifiable)'),
    );
    expect(vText, contains('cooling/fanDirection/vertical (valeur swing, lecture seule)'));
  });

  test('sans fanControl, ou avec un fanControl illisible, il n\'y a pas de résumé', () {
    expect(onectaFanSummary({'embeddedId': 'x'}), isNull);
    expect(
      onectaFanSummary({
        'fanControl': {'value': 3},
      }),
      isNull,
    );
    expect(onectaFanSummary(null), isNull);
  });

  test('un résumé trop long est coupé', () {
    final vModes = {
      for (var vIndex = 0; vIndex < 80; vIndex++)
        'mode$vIndex': {
          'fanSpeed': {'value': 'auto', 'settable': true},
        },
    };

    final vText = onectaFanSummary({
      'fanControl': {
        'value': {'operationModes': vModes},
      },
    })!;

    expect(vText.length, onectaFanSummaryMax + 1);
    expect(vText.endsWith('…'), isTrue);
  });

  test('un résumé se découpe en lignes courtes, à la frontière de deux réglages', () {
    final vSummary = List.generate(
      20,
      (pIndex) => 'cooling/fanSpeed/réglage$pIndex (valeur auto)',
    ).join(' ; ');

    final vLines = onectaFanLines(vSummary);

    expect(vLines.length, greaterThan(1));
    expect(vLines.every((pLine) => pLine.length <= onectaFanLineMax), isTrue);
    expect(vLines.join(' ; '), vSummary);
    expect(onectaFanLines(''), isEmpty);
  });

  test('une unité lue garde son résumé, sans qu\'il entre dans son fichier', () {
    final vBody =
        '[{"id":"d1","deviceModel":"Perfera","isCloudConnectionUp":{"value":true},'
        '"managementPoints":[{"embeddedId":"climateControl","managementPointType":"climateControl",'
        '"onOffMode":{"value":"on"},"fanControl":{"value":{"operationModes":'
        '{"heating":{"fanSpeed":{"currentMode":{"value":"quiet","settable":true}}}}}}}]}]';

    final vClim = parseOnectaDevices(vBody).single;

    expect(vClim.fanInfo, contains('heating/fanSpeed/currentMode (valeur quiet, modifiable)'));
    expect(vClim.toJson().containsKey('fanInfo'), isFalse);
  });
}
