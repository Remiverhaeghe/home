/// Liste des capteurs à l'accueil : favoris, tri, filtre, capteurs nouveaux, regroupement par étage.
library;

import 'dart:convert';

import 'home_indicators.dart';
import 'house.dart';
import 'reading.dart';

enum ListSort { place, name, warmest, coolest, mostHumid, freshest }

enum ListFilter { all, favorites, fresh, unplaced }

/// Un capteur est « nouveau » tant que son premier relevé a moins de ce nombre de jours et qu'il
/// n'est pas rangé dans une pièce.
const freshSensorDays = 7;

class ListPrefs {
  const ListPrefs({
    this.sort = ListSort.place,
    this.filter = ListFilter.all,
    this.grouped = true,
    this.favorites = const {},
    this.indicators = const [],
  });

  final ListSort sort;
  final ListFilter filter;

  /// Capteurs regroupés par étage (comme avant) ou en une seule liste.
  final bool grouped;

  /// Identifiants des capteurs favoris.
  final Set<String> favorites;

  /// Indicateurs montrés en haut de l'accueil, dans l'ordre du choix (quatre au plus).
  final List<HomeIndicator> indicators;

  ListPrefs copyWith({
    ListSort? sort,
    ListFilter? filter,
    bool? grouped,
    Set<String>? favorites,
    List<HomeIndicator>? indicators,
  }) => ListPrefs(
    sort: sort ?? this.sort,
    filter: filter ?? this.filter,
    grouped: grouped ?? this.grouped,
    favorites: favorites ?? this.favorites,
    indicators: indicators ?? this.indicators,
  );

  /// Vrai quand l'affichage de départ est modifié (tri, filtre ou liste à plat).
  bool get isCustom => sort != ListSort.place || filter != ListFilter.all || !grouped;
}

/// Vrai pour un capteur sans emplacement dont le premier relevé est récent.
bool isFreshSensor(Sensor pSensor, House pHouse, DateTime pNow) {
  if (pSensor.readings.isEmpty || !pHouse.placeOf(pSensor.name).isEmpty) {
    return false;
  }

  return pNow.difference(pSensor.readings.first.at) <= const Duration(days: freshSensorDays);
}

/// Un bloc de la liste : les favoris, un étage, le dehors, les capteurs sans emplacement, ou toute
/// la liste à plat.
class ListSection {
  const ListSection({
    required this.sensors,
    this.floor,
    this.outdoor = false,
    this.favorites = false,
    this.flat = false,
  });

  final List<Sensor> sensors;
  final int? floor;
  final bool outdoor;
  final bool favorites;
  final bool flat;
}

bool _keep(ListFilter pFilter, Sensor pSensor, ListPrefs pPrefs, House pHouse, DateTime pNow) =>
    switch (pFilter) {
      ListFilter.all => true,
      ListFilter.favorites => pPrefs.favorites.contains(pSensor.name),
      ListFilter.fresh => isFreshSensor(pSensor, pHouse, pNow),
      ListFilter.unplaced => pHouse.placeOf(pSensor.name).isEmpty,
    };

List<Sensor> _sorted(List<Sensor> pSensors, ListSort pSort) {
  if (pSort == ListSort.place) {
    return pSensors;
  }
  // Un capteur sans relevé passe après les autres, quel que soit le sens du tri
  int compare(Sensor pA, Sensor pB) {
    int cmp(double? pX, double? pY, {required bool pDesc}) {
      if (pX == null || pY == null) {
        return pX == null && pY == null
            ? 0
            : pX == null
            ? 1
            : -1;
      }

      return pDesc ? pY.compareTo(pX) : pX.compareTo(pY);
    }

    final vResult = switch (pSort) {
      ListSort.name => pA.title.toLowerCase().compareTo(pB.title.toLowerCase()),
      ListSort.warmest => cmp(pA.last?.temp, pB.last?.temp, pDesc: true),
      ListSort.coolest => cmp(pA.last?.temp, pB.last?.temp, pDesc: false),
      ListSort.mostHumid => cmp(pA.last?.humidity, pB.last?.humidity, pDesc: true),
      ListSort.freshest => cmp(
        pA.last?.at.millisecondsSinceEpoch.toDouble(),
        pB.last?.at.millisecondsSinceEpoch.toDouble(),
        pDesc: true,
      ),
      ListSort.place => 0,
    };

    return vResult != 0 ? vResult : pA.title.toLowerCase().compareTo(pB.title.toLowerCase());
  }

  return [...pSensors]..sort(compare);
}

/// Les blocs à afficher. Les favoris viennent d'abord, sans être répétés dans leur étage ; le
/// filtre retire les autres ; le tri joue à l'intérieur de chaque bloc.
List<ListSection> listSections(
  List<Sensor> pSensors,
  House pHouse,
  ListPrefs pPrefs,
  DateTime pNow,
) {
  final vKept = [
    for (final vSensor in pSensors)
      if (_keep(pPrefs.filter, vSensor, pPrefs, pHouse, pNow)) vSensor,
  ];
  final vFavorites = [
    for (final vSensor in vKept)
      if (pPrefs.favorites.contains(vSensor.name)) vSensor,
  ];
  final vOthers = [
    for (final vSensor in vKept)
      if (!pPrefs.favorites.contains(vSensor.name)) vSensor,
  ];
  if (!pPrefs.grouped) {
    return [
      if (vFavorites.isNotEmpty)
        ListSection(sensors: _sorted(vFavorites, pPrefs.sort), favorites: true),
      if (vOthers.isNotEmpty) ListSection(sensors: _sorted(vOthers, pPrefs.sort), flat: true),
    ];
  }

  return [
    if (vFavorites.isNotEmpty)
      ListSection(sensors: _sorted(vFavorites, pPrefs.sort), favorites: true),
    for (final vGroup in groupSensors(vOthers, pHouse))
      ListSection(
        sensors: _sorted(vGroup.sensors, pPrefs.sort),
        floor: vGroup.floor,
        outdoor: vGroup.outdoor,
      ),
  ];
}

/// Fichier `liste.json`, version 1.
String listPrefsJson(ListPrefs pPrefs) => jsonEncode({
  'version': 1,
  'sort': pPrefs.sort.name,
  'filter': pPrefs.filter.name,
  'grouped': pPrefs.grouped,
  'favorites': pPrefs.favorites.toList()..sort(),
  'indicators': [for (final vKind in pPrefs.indicators) vKind.name],
});

/// Relit le fichier ; une valeur inconnue ou un fichier abîmé redonnent l'affichage de départ.
ListPrefs parseListPrefs(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return const ListPrefs();
  }
  if (vRoot is! Map<String, dynamic> || vRoot['version'] != 1) {
    return const ListPrefs();
  }
  final vFavorites = vRoot['favorites'];
  final vSortName = vRoot['sort'];
  final vFilterName = vRoot['filter'];
  final vIndicators = vRoot['indicators'];

  return ListPrefs(
    sort: ListSort.values.where((pS) => pS.name == vSortName).firstOrNull ?? ListSort.place,
    filter: ListFilter.values.where((pF) => pF.name == vFilterName).firstOrNull ?? ListFilter.all,
    grouped: vRoot['grouped'] != false,
    favorites: vFavorites is List ? {...vFavorites.whereType<String>()} : const {},
    indicators: vIndicators is List
        ? [
            ...{
              for (final vName in vIndicators.whereType<String>())
                ?HomeIndicator.values.where((pKind) => pKind.name == vName).firstOrNull,
            },
          ].take(maxIndicators).toList()
        : const [],
  );
}
