import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/sensor_list.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  Sensor sensor(String pName, {double? pTemp, double pHumidity = 50, int pAgeDays = 30}) => Sensor(
    name: pName,
    readings: [
      if (pTemp != null) ...[
        Reading(
          at: vNow.subtract(Duration(days: pAgeDays)),
          temp: pTemp,
          humidity: pHumidity,
        ),
        Reading(at: vNow.subtract(const Duration(hours: 1)), temp: pTemp, humidity: pHumidity),
      ],
    ],
  );

  const vHouse = House(
    places: {
      'salon': SensorPlace(room: 'Salon', floor: 0),
      'chambre': SensorPlace(room: 'Chambre', floor: 1),
      'bureau': SensorPlace(room: 'Bureau', floor: 1),
      'jardin': SensorPlace(room: 'Jardin', outdoor: true),
    },
  );

  final vSensors = [
    sensor('salon', pTemp: 21, pHumidity: 45),
    sensor('chambre', pTemp: 17, pHumidity: 62),
    sensor('bureau', pTemp: 19, pHumidity: 40),
    sensor('jardin', pTemp: 8, pHumidity: 80),
    sensor('neuf', pTemp: 20, pAgeDays: 2),
    sensor('vieux', pTemp: 20),
    sensor('muet'),
  ];

  List<String> names(List<ListSection> pSections) => [
    for (final vSection in pSections)
      for (final vSensor in vSection.sensors) vSensor.name,
  ];

  test('par défaut, les capteurs sont groupés par étage comme avant', () {
    final vSections = listSections(vSensors, vHouse, const ListPrefs(), vNow);

    expect(vSections.map((pS) => pS.floor), [0, 1, null, null]);
    expect(vSections[2].outdoor, isTrue);
    expect(vSections.last.sensors.map((pS) => pS.name), ['neuf', 'vieux', 'muet']);
  });

  test('les favoris passent en tête sans être répétés dans leur étage', () {
    final vSections = listSections(
      vSensors,
      vHouse,
      const ListPrefs(favorites: {'bureau', 'jardin'}),
      vNow,
    );

    expect(vSections.first.favorites, isTrue);
    expect(vSections.first.sensors.map((pS) => pS.name), ['bureau', 'jardin']);
    expect(names(vSections).where((pName) => pName == 'bureau'), hasLength(1));
    expect(names(vSections), hasLength(vSensors.length));
  });

  test('à plat, le tri joue sur toute la liste, sans relevé en dernier', () {
    final vWarm = listSections(
      vSensors,
      vHouse,
      const ListPrefs(sort: ListSort.warmest, grouped: false),
      vNow,
    );
    final vCool = listSections(
      vSensors,
      vHouse,
      const ListPrefs(sort: ListSort.coolest, grouped: false),
      vNow,
    );

    expect(vWarm.single.flat, isTrue);
    expect(names(vWarm), ['salon', 'neuf', 'vieux', 'bureau', 'chambre', 'jardin', 'muet']);
    expect(names(vCool), ['jardin', 'chambre', 'bureau', 'neuf', 'vieux', 'salon', 'muet']);
  });

  test('tri par humidité, par nom et par dernier relevé', () {
    expect(
      names(
        listSections(
          vSensors,
          vHouse,
          const ListPrefs(sort: ListSort.mostHumid, grouped: false),
          vNow,
        ),
      ).take(3),
      ['jardin', 'chambre', 'neuf'],
    );
    expect(
      names(
        listSections(vSensors, vHouse, const ListPrefs(sort: ListSort.name, grouped: false), vNow),
      ).take(3),
      ['bureau', 'chambre', 'jardin'],
    );
    expect(
      names(
        listSections(
          vSensors,
          vHouse,
          const ListPrefs(sort: ListSort.freshest, grouped: false),
          vNow,
        ),
      ).last,
      'muet',
    );
  });

  test(
    'un capteur est nouveau s\'il n\'est pas rangé et a commencé il y a moins d\'une semaine',
    () {
      expect(isFreshSensor(sensor('neuf', pTemp: 20, pAgeDays: 2), vHouse, vNow), isTrue);
      expect(isFreshSensor(sensor('vieux', pTemp: 20), vHouse, vNow), isFalse);
      expect(isFreshSensor(sensor('salon', pTemp: 20, pAgeDays: 1), vHouse, vNow), isFalse);
      expect(isFreshSensor(sensor('muet'), vHouse, vNow), isFalse);
    },
  );

  test('les filtres gardent favoris, nouveaux ou capteurs sans emplacement', () {
    List<String> filtered(ListFilter pFilter, {Set<String> pFavorites = const {}}) => names(
      listSections(vSensors, vHouse, ListPrefs(filter: pFilter, favorites: pFavorites), vNow),
    );

    expect(filtered(ListFilter.favorites, pFavorites: {'salon'}), ['salon']);
    expect(filtered(ListFilter.fresh), ['neuf']);
    expect(filtered(ListFilter.unplaced), ['neuf', 'vieux', 'muet']);
    expect(filtered(ListFilter.favorites), isEmpty);
  });

  test('le fichier garde l\'affichage et les favoris', () {
    final vBack = parseListPrefs(
      listPrefsJson(
        const ListPrefs(
          sort: ListSort.warmest,
          filter: ListFilter.favorites,
          grouped: false,
          favorites: {'b', 'a'},
        ),
      ),
    );

    expect(vBack.sort, ListSort.warmest);
    expect(vBack.filter, ListFilter.favorites);
    expect(vBack.grouped, isFalse);
    expect(vBack.favorites, {'a', 'b'});
    expect(vBack.isCustom, isTrue);
    expect(const ListPrefs().isCustom, isFalse);
  });

  test('un fichier abîmé, d\'une autre version ou à valeur inconnue redonne le départ', () {
    expect(parseListPrefs('pas du json').isCustom, isFalse);
    expect(parseListPrefs('{"version":2,"sort":"name"}').sort, ListSort.place);
    final vOdd = parseListPrefs('{"version":1,"sort":"inconnu","filter":3,"favorites":[1,"x"]}');
    expect(vOdd.sort, ListSort.place);
    expect(vOdd.filter, ListFilter.all);
    expect(vOdd.favorites, {'x'});
  });
}
