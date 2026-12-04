/// Liste des lieux (pièces) proposés partout où l'on nomme une pièce : emplacement d'un capteur,
/// pièce du plan. Elle évite les variantes d'un même nom (« Salon », « salon », « Séjour »).
library;

import 'dart:convert';

/// Version du fichier `lieux.json`.
const placeListFileVersion = 1;

/// Lieux proposés tant que l'utilisateur n'a pas fait sa propre liste.
const defaultPlaceNames = [
  'Salon',
  'Cuisine',
  'Chambre',
  'Salle de bain',
  'Salle d\'eau',
  'WC',
  'Bureau',
  'Buanderie',
  'Cellier',
  'Couloir',
  'Entrée',
  'Garage',
];

/// Pourquoi un lieu est refusé.
enum PlaceProblem { empty, duplicate, unknown }

/// Liste ordonnée de noms de lieux, sans doublon (la casse ne compte pas).
class PlaceList {
  const PlaceList([this.names = defaultPlaceNames]);

  final List<String> names;

  bool contains(String pName) => _indexOf(pName) >= 0;

  int _indexOf(String pName) {
    final vKey = pName.trim().toLowerCase();

    return names.indexWhere((pItem) => pItem.toLowerCase() == vKey);
  }

  /// Nom de la liste qui correspond à [pName] à la casse près, sinon [pName] nettoyé.
  String canonical(String pName) {
    final vIndex = _indexOf(pName);

    return vIndex >= 0 ? names[vIndex] : pName.trim();
  }

  (PlaceList, PlaceProblem?) add(String pName) {
    final vName = pName.trim();
    if (vName.isEmpty) {
      return (this, PlaceProblem.empty);
    }
    if (contains(vName)) {
      return (this, PlaceProblem.duplicate);
    }

    return (PlaceList([...names, vName]), null);
  }

  /// Renomme un lieu en gardant sa place ; changer seulement la casse est permis.
  (PlaceList, PlaceProblem?) rename(String pFrom, String pTo) {
    final vIndex = names.indexOf(pFrom);
    final vName = pTo.trim();
    if (vIndex < 0) {
      return (this, PlaceProblem.unknown);
    }
    if (vName.isEmpty) {
      return (this, PlaceProblem.empty);
    }
    final vOther = _indexOf(vName);
    if (vOther >= 0 && vOther != vIndex) {
      return (this, PlaceProblem.duplicate);
    }
    final vNames = [...names];
    vNames[vIndex] = vName;

    return (PlaceList(vNames), null);
  }

  PlaceList remove(String pName) => PlaceList([
    for (final vItem in names)
      if (vItem != pName) vItem,
  ]);

  /// Déplace un lieu d'une position à une autre (même convention que `ReorderableListView`).
  PlaceList move(int pFrom, int pTo) {
    if (pFrom < 0 || pFrom >= names.length) {
      return this;
    }
    final vNames = [...names];
    final vItem = vNames.removeAt(pFrom);
    final vTarget = (pTo > pFrom ? pTo - 1 : pTo).clamp(0, vNames.length);
    vNames.insert(vTarget, vItem);

    return PlaceList(vNames);
  }

  /// Noms de pièces utilisés mais absents de la liste (variantes ou oublis), sans doublon à la
  /// casse près, dans l'ordre où on les rencontre.
  List<String> unlisted(Iterable<String> pUsed) =>
      choices(pUsed).skip(names.length).toList();

  /// Propositions pour une saisie : les lieux de la liste, puis ceux déjà utilisés ailleurs mais
  /// absents de la liste, pour qu'aucun nom existant ne disparaisse des choix.
  List<String> choices(Iterable<String> pUsed) {
    final rChoices = [...names];
    for (final vUsed in pUsed) {
      final vName = vUsed.trim();
      if (vName.isNotEmpty &&
          !rChoices.any((pItem) => pItem.toLowerCase() == vName.toLowerCase())) {
        rChoices.add(vName);
      }
    }

    return rChoices;
  }
}

String placeListJson(PlaceList pList) => const JsonEncoder.withIndent(
  '  ',
).convert({'version': placeListFileVersion, 'lieux': pList.names});

/// Relit `lieux.json` ; un fichier illisible redonne la liste par défaut plutôt que de bloquer.
PlaceList parsePlaceList(String pText) {
  try {
    final vData = jsonDecode(pText);
    if (vData is Map && vData['lieux'] is List) {
      final vNames = <String>[];
      var vList = const PlaceList([]);
      for (final vItem in vData['lieux'] as List) {
        if (vItem is String) {
          final (vNext, vProblem) = vList.add(vItem);
          if (vProblem == null) {
            vList = vNext;
            vNames.add(vItem.trim());
          }
        }
      }

      return PlaceList(vNames);
    }
  } on FormatException {
    // Fichier abîmé : on repart de la liste par défaut
  }

  return const PlaceList();
}
