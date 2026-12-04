import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/place_list.dart';

void main() {
  const vList = PlaceList(['Salon', 'Cuisine', 'Chambre']);

  test('ajouter refuse un nom vide ou déjà pris, la casse ne comptant pas', () {
    expect(vList.add('  ').$2, PlaceProblem.empty);
    expect(vList.add('salon').$2, PlaceProblem.duplicate);
    final (vNext, vProblem) = vList.add('  Bureau ');
    expect(vProblem, isNull);
    expect(vNext.names, ['Salon', 'Cuisine', 'Chambre', 'Bureau']);
  });

  test('renommer garde la place, accepte un changement de casse et refuse un doublon', () {
    expect(vList.rename('Cuisine', 'Cuisine ouverte').$1.names[1], 'Cuisine ouverte');
    expect(vList.rename('Salon', 'SALON').$2, isNull);
    expect(vList.rename('Salon', 'chambre').$2, PlaceProblem.duplicate);
    expect(vList.rename('Salon', ' ').$2, PlaceProblem.empty);
    expect(vList.rename('Cave', 'Autre').$2, PlaceProblem.unknown);
  });

  test('retirer et ranger', () {
    expect(vList.remove('Cuisine').names, ['Salon', 'Chambre']);
    expect(vList.move(0, 3).names, ['Cuisine', 'Chambre', 'Salon']);
    expect(vList.move(2, 0).names, ['Chambre', 'Salon', 'Cuisine']);
    expect(vList.move(9, 0).names, vList.names);
  });

  test('le nom canonique reprend la casse de la liste', () {
    expect(vList.canonical(' salon '), 'Salon');
    expect(vList.canonical(' Cave '), 'Cave');
    expect(vList.contains('CUISINE'), isTrue);
    expect(vList.contains('Cave'), isFalse);
  });

  test('les choix ajoutent les noms déjà utilisés mais absents de la liste', () {
    expect(vList.choices(['salon', 'Cave', ' ', 'cave']), ['Salon', 'Cuisine', 'Chambre', 'Cave']);
  });

  test('les noms utilisés hors liste sont repérés une seule fois', () {
    expect(vList.unlisted(['salon', 'Cave', 'cave', ' ', 'Garage']), ['Cave', 'Garage']);
    expect(vList.unlisted(['Salon']), isEmpty);
  });

  test('la liste s\'écrit et se relit, un fichier abîmé redonne la liste de départ', () {
    expect(parsePlaceList(placeListJson(vList)).names, vList.names);
    expect(parsePlaceList('pas du json').names, defaultPlaceNames);
    expect(parsePlaceList('{"lieux": ["A", "a", 3, " ", "B"]}').names, ['A', 'B']);
    expect(parsePlaceList('[1]').names, defaultPlaceNames);
  });

  test('renommer une pièce la change sur tous les capteurs qui y sont rangés', () {
    const vHouse = House(
      places: {
        'a': SensorPlace(room: 'Salon', floor: 0, area: 20),
        'b': SensorPlace(room: ' salon ', floor: 0),
        'c': SensorPlace(room: 'Chambre', floor: 1),
      },
    );

    final vNext = vHouse.withRoomRenamed('Salon', 'Séjour');

    expect(vNext.places['a']!.room, 'Séjour');
    expect(vNext.places['a']!.area, 20);
    expect(vNext.places['b']!.room, 'Séjour');
    expect(vNext.places['c']!.room, 'Chambre');
  });
}
