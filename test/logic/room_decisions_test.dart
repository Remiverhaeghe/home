import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/command_history.dart';
import 'package:home/logic/home_widget.dart';
import 'package:home/logic/room_decisions.dart';
import 'package:home/logic/rooms.dart';

void main() {
  RoomStatus room(String pName, List<String> pSensors) => RoomStatus(
    room: pName,
    floor: 0,
    sensors: pSensors,
    temp: 20,
    humidity: 50,
    range: const HumidityRange(40, 60),
  );

  CommandEntry plan(int pHour, int pMinute, String pText) => CommandEntry(
    at: DateTime(2026, 12, 11, pHour, pMinute),
    kind: CommandKind.ac,
    text: pText,
    source: CommandSource.plan,
  );

  const vUnits = [
    AcUnit(name: 'Salon', host: '192.168.1.20', sensorName: 'sonde-salon'),
    AcUnit(name: 'Chambre', host: '192.168.1.21', sensorName: 'sonde-chambre'),
  ];

  test('la décision du plan rejoint la pièce du capteur de la clim', () {
    final vDecisions = roomDecisions(
      [
        room('Salon', ['sonde-salon']),
        room('Cave', ['sonde-cave']),
      ],
      vUnits,
      [plan(4, 58, 'clim Salon : marche confort 21 °C (préchauffage avant 07:00)')],
    );

    expect(vDecisions.keys, ['salon']);
    expect(vDecisions['salon'], '04:58 · marche confort 21 °C (préchauffage avant 07:00)');
  });

  test('la plus récente l\'emporte et une commande manuelle ne compte pas', () {
    final vDecisions = roomDecisions(
      [
        room('Salon', ['sonde-salon']),
      ],
      vUnits,
      [
        plan(4, 58, 'clim Salon : ancienne'),
        plan(7, 2, 'clim Salon : récente'),
        CommandEntry(
          at: DateTime(2026, 12, 11, 9),
          kind: CommandKind.ac,
          text: 'clim Salon : à la main',
        ),
      ],
    );

    expect(vDecisions['salon'], '07:02 · récente');
  });

  test('un texte long est coupé pour le widget', () {
    final vDecisions = roomDecisions(
      [
        room('Salon', ['sonde-salon']),
      ],
      vUnits,
      [plan(8, 0, 'clim Salon : ${'x' * 200}')],
    );

    expect(vDecisions['salon']!.length, widgetDecisionMax);
    expect(vDecisions['salon'], endsWith('…'));
  });

  test('une clim sans capteur ou sans décision ne donne rien', () {
    expect(
      roomDecisions(
        [
          room('Salon', ['sonde-salon']),
        ],
        const [AcUnit(name: 'Salon', host: '192.168.1.20')],
        [plan(8, 0, 'clim Salon : marche')],
      ),
      isEmpty,
    );
    expect(
      roomDecisions(
        [
          room('Salon', ['sonde-salon']),
        ],
        vUnits,
        const [],
      ),
      isEmpty,
    );
  });

  test('widget.json porte la décision de la pièce, et seulement elle', () {
    final vJson =
        jsonDecode(
              widgetJson(
                [
                  room('Salon', ['a']),
                  room('Cave', ['b']),
                ],
                DateTime(2026, 12, 11),
                const [],
                const [],
                const {},
                {'salon': '04:58 · marche'},
              ),
            )
            as Map;
    final vRooms = vJson['pieces'] as List;
    final vByName = {
      for (final vRoom in vRooms.cast<Map<String, Object?>>()) vRoom['nom']: vRoom,
    };

    expect(vByName['Salon']!['decision'], '04:58 · marche');
    expect(vByName['Cave']!.containsKey('decision'), isFalse);
  });
}
