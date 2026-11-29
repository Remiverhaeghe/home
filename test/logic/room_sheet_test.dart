import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/notes.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/room_sheet.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  Sensor sensor(String pName, List<double> pTemps, {int pDaysAgo = 0}) => Sensor(
    name: pName,
    readings: [
      for (final (vIndex, vTemp) in pTemps.indexed)
        Reading(
          at: vNow.subtract(Duration(days: pDaysAgo, hours: pTemps.length - vIndex)),
          temp: vTemp,
          humidity: 50,
        ),
    ],
  );

  const vHouse = House(
    places: {
      'a': SensorPlace(room: 'Salon', floor: 0, area: 25, ceiling: 2.5),
      'b': SensorPlace(room: ' salon ', floor: 0),
      'c': SensorPlace(room: 'Chambre', floor: 1),
      'd': SensorPlace(room: 'Salon', outdoor: true),
    },
  );

  test('la fiche réunit les capteurs de la pièce, casse et espaces ignorés', () {
    final vSheet = roomSheet(
      'SALON',
      [
        sensor('a', [20, 22]),
        sensor('b', [18, 19]),
        sensor('c', [15]),
        sensor('d', [5]),
      ],
      vHouse,
      const [],
      vNow,
    );

    expect(vSheet, isNotNull);
    expect(vSheet!.sensors, ['a', 'b']);
    expect(vSheet.floor, 0);
    expect(vSheet.temp, closeTo(20.5, 1e-9));
    expect(vSheet.tempMin, 18);
    expect(vSheet.tempMax, 22);
    expect(vSheet.tempMean, closeTo(19.75, 1e-9));
    expect(vSheet.area, 25);
    expect(vSheet.volume, 62.5);
    expect(vSheet.readingCount, 4);
  });

  test('sans capteur dans la pièce, il n\'y a pas de fiche', () {
    expect(
      roomSheet(
        'Cave',
        [
          sensor('a', [20]),
        ],
        vHouse,
        const [],
        vNow,
      ),
      isNull,
    );
  });

  test('les relevés de plus d\'une semaine ne comptent pas dans les extrêmes', () {
    final vSheet = roomSheet(
      'Chambre',
      [
        sensor('c', [10], pDaysAgo: 9),
      ],
      vHouse,
      const [],
      vNow,
    );

    expect(vSheet!.tempMin, isNull);
    expect(vSheet.readingCount, 0);
    expect(vSheet.temp, 10);
  });

  test('sans volume quand la hauteur manque', () {
    final vSheet = roomSheet(
      'Chambre',
      [
        sensor('c', [10]),
      ],
      vHouse,
      const [],
      vNow,
    );

    expect(vSheet!.volume, isNull);
    expect(vSheet.area, isNull);
  });

  test('les notes de la pièce et celles de ses capteurs sont reprises, pas les autres', () {
    final vNotes = [
      HouseNote(at: DateTime(2026, 11, 1), text: 'Peinture', room: 'salon'),
      HouseNote(at: DateTime(2026, 10, 1), text: 'Fenêtre', sensor: 'a'),
      HouseNote(at: DateTime(2026, 9, 1), text: 'Chambre', room: 'Chambre'),
      HouseNote(at: DateTime(2026, 8, 1), text: 'Maison'),
    ];

    final vSheet = roomSheet(
      'Salon',
      [
        sensor('a', [20]),
      ],
      vHouse,
      vNotes,
      vNow,
    );

    expect(vSheet!.notes.map((pNote) => pNote.text), ['Peinture', 'Fenêtre']);
  });

  test('la pièce d\'une note survit au fichier, et un fichier ancien se relit', () {
    final vBack = parseNotes(
      notesJson([HouseNote(at: DateTime(2026, 5, 1), text: 'Placo', room: 'Garage')]),
    );
    final vOld = parseNotes(
      jsonEncode({
        'version': 1,
        'notes': [
          {'at': '2026-05-01T00:00:00.000', 'text': 'Ancienne', 'sensor': null},
        ],
      }),
    );

    expect(vBack.single.room, 'Garage');
    expect(vOld.single.room, isNull);
    expect(notesJson([HouseNote(at: DateTime(2026, 5, 1), text: 'x')]), isNot(contains('room')));
  });
}
