/// Où se trouve ce dont parle une ligne du journal : un capteur ou une clim y est désigné par son
/// identifiant court, on lui ajoute sa pièce et son étage pour le reconnaître sans chercher.
library;

import 'ac_units.dart';
import 'host_mask.dart';
import 'house.dart';

String _floorLabel(int pFloor) => switch (pFloor) {
  -1 => 'sous-sol',
  0 => 'rez-de-chaussée',
  1 => '1er étage',
  2 => '2e étage',
  _ => 'combles',
};

/// Ce que le journal écrit (nom d'un capteur, adresse masquée d'une clim) associé à son lieu.
class LogLabels {
  const LogLabels([this.entries = const {}]);

  final Map<String, String> entries;

  /// Ajoute « · lieu » après la première apparition de chaque nom connu. Un texte qui porte déjà
  /// le lieu n'est pas modifié une seconde fois.
  String decorate(String pText) {
    var rText = pText;
    final vKeys = entries.keys.toList()..sort((pA, pB) => pB.length.compareTo(pA.length));
    for (final vKey in vKeys) {
      final vAt = rText.indexOf(vKey);
      if (vAt < 0) {
        continue;
      }
      final vEnd = vAt + vKey.length;
      final vTag = ' · ${entries[vKey]}';
      if (rText.startsWith(vTag, vEnd)) {
        continue;
      }
      rText = '${rText.substring(0, vEnd)}$vTag${rText.substring(vEnd)}';
    }

    return rText;
  }
}

/// Lieu d'un capteur : « Salon, rez-de-chaussée », « extérieur », ou vide s'il n'est pas placé.
String placeLabel(SensorPlace pPlace) {
  if (pPlace.outdoor) {
    return pPlace.room.trim().isEmpty ? 'extérieur' : '${pPlace.room.trim()}, extérieur';
  }
  final vParts = [
    if (pPlace.room.trim().isNotEmpty) pPlace.room.trim(),
    ?(pPlace.floor == null ? null : _floorLabel(pPlace.floor!)),
  ];

  return vParts.join(', ');
}

/// Lieux des capteurs de [pHouse] et des clims de [pUnits] (par leur adresse masquée, comme le
/// journal l'écrit) : une clim porte son nom, et la pièce de son capteur quand il est placé.
LogLabels buildLogLabels(House pHouse, List<AcUnit> pUnits) {
  final rEntries = <String, String>{};
  for (final vEntry in pHouse.places.entries) {
    final vLabel = placeLabel(vEntry.value);
    if (vLabel.isNotEmpty) {
      rEntries[vEntry.key] = vLabel;
    }
  }
  for (final vUnit in pUnits) {
    final vSensorPlace = vUnit.sensorName == null
        ? ''
        : placeLabel(pHouse.placeOf(vUnit.sensorName!));
    rEntries[maskHost(vUnit.host)] = [
      'clim ${vUnit.name}',
      if (vSensorPlace.isNotEmpty) vSensorPlace,
    ].join(', ');
  }

  return LogLabels(rEntries);
}
