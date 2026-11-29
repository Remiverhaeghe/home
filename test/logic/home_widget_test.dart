import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/home_widget.dart';
import 'package:home/logic/rooms.dart';

void main() {
  RoomStatus room(String pName, double pTemp) => RoomStatus(
    room: pName,
    floor: 0,
    sensors: const ['a'],
    temp: pTemp,
    humidity: 49.5,
    range: const HumidityRange(40, 60),
  );

  test('température arrondie au dixième, humidité à l\'unité', () {
    final vJson = jsonDecode(widgetJson([room('Salon', 20.46)], DateTime(2026, 12, 7))) as Map;
    final vSalon = (vJson['pieces'] as List).single as Map;

    expect(vSalon['temp'], 20.5);
    expect(vSalon['hum'], 50);
  });

  List<String> names(String pJson) => [
    for (final vRoom in (jsonDecode(pJson) as Map)['pieces'] as List)
      (vRoom as Map)['nom'] as String,
  ];

  test('sans choix, ordre alphabétique sans tenir compte de la casse, six pièces au plus', () {
    final vRooms = [
      for (final vName in ['cave', 'Bureau', 'Atelier', 'Salon', 'Chambre', 'Dressing', 'Garage'])
        room(vName, 15),
    ];

    expect(names(widgetJson(vRooms, DateTime(2026, 12, 7))), [
      'Atelier',
      'Bureau',
      'cave',
      'Chambre',
      'Dressing',
      'Garage',
    ]);
  });

  test('les pièces choisies passent dans l\'ordre choisi, une pièce inconnue est ignorée', () {
    final vRooms = [room('Salon', 20), room('Cave', 12), room('Bureau', 19)];

    expect(names(widgetJson(vRooms, DateTime(2026, 12, 7), ['cave', 'Garage', 'Salon'])), [
      'Cave',
      'Salon',
    ]);
  });

  test('un choix qui ne correspond à aucune pièce laisse Home choisir', () {
    final vRooms = [room('Salon', 20), room('Bureau', 19)];

    expect(names(widgetJson(vRooms, DateTime(2026, 12, 7), ['Garage'])), ['Bureau', 'Salon']);
  });

  test('les pièces choisies s\'écrivent et se relisent, un fichier abîmé laisse Home choisir', () {
    expect(parseWidgetRooms(widgetRoomsJson(['Salon', 'Cave'])), ['Salon', 'Cave']);
    expect(parseWidgetRooms('pas du json'), isEmpty);
    expect(parseWidgetRooms('["A", 3, ""]'), ['A']);
  });

  test('les alertes sont limitées à ce que le widget affiche', () {
    final vJson =
        jsonDecode(
              widgetJson(
                [room('Salon', 20)],
                DateTime(2026, 12, 7),
                const [],
                ['a', 'b', 'c', 'd'],
              ),
            )
            as Map;

    expect(vJson['alertes'], ['a', 'b', 'c']);
  });

  test('la mini-courbe d\'une pièce est arrondie et retrouvée sans tenir compte de la casse', () {
    final vJson =
        jsonDecode(
              widgetJson(
                [room('Salon', 20)],
                DateTime(2026, 12, 7),
                const [],
                const [],
                {
                  'salon': [18.04, 19.26, 20],
                },
              ),
            )
            as Map;
    final vSalon = (vJson['pieces'] as List).single as Map;

    expect(vSalon['courbe'], [18.0, 19.3, 20.0]);
  });

  test('sans courbe connue, le widget reçoit une liste vide', () {
    final vJson = jsonDecode(widgetJson([room('Salon', 20)], DateTime(2026, 12, 7))) as Map;

    expect(((vJson['pieces'] as List).single as Map)['courbe'], isEmpty);
  });
}
