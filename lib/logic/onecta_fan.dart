/// Ce que le cloud Onecta annonce pour le ventilateur et le flux d'air d'une unité (`fanControl`),
/// résumé en une ligne pour le journal détaillé : les chemins, les valeurs permises et si chaque
/// réglage est modifiable. Sert à savoir quels boutons proposer avant d'en écrire un.
library;

/// Longueur maximale de la ligne, pour ne pas noyer le journal.
const onectaFanSummaryMax = 3000;

/// Longueur d'une ligne du journal détaillé, qui coupe au-delà de 230 caractères.
const onectaFanLineMax = 150;

/// Découpe un résumé en lignes de [onectaFanLineMax] caractères au plus, à la frontière de deux
/// réglages, pour que le journal détaillé ne les coupe pas.
List<String> onectaFanLines(String pSummary) {
  final rLines = <String>[];
  var vCurrent = '';
  for (final vPart in pSummary.split(' ; ')) {
    if (vCurrent.isNotEmpty && vCurrent.length + vPart.length + 3 > onectaFanLineMax) {
      rLines.add(vCurrent);
      vCurrent = vPart;
    } else {
      vCurrent = vCurrent.isEmpty ? vPart : '$vCurrent ; $vPart';
    }
  }
  if (vCurrent.isNotEmpty) {
    rLines.add(vCurrent);
  }

  return rLines;
}

/// Résumé du `fanControl` d'un point de gestion, null s'il n'y en a pas. Ne garde que des noms de
/// réglages et leurs valeurs : aucun identifiant ni adresse.
String? onectaFanSummary(Object? pPoint) {
  final vFan = _child(_child(pPoint, 'fanControl'), 'value');
  final vModes = _child(vFan, 'operationModes');
  if (vModes is! Map<String, dynamic> || vModes.isEmpty) {
    return null;
  }
  final vParts = <String>[];
  for (final vMode in vModes.entries) {
    _describe(vMode.value, vMode.key, vParts);
  }
  final vText = vParts.join(' ; ');

  return vText.length <= onectaFanSummaryMax
      ? vText
      : '${vText.substring(0, onectaFanSummaryMax)}…';
}

Object? _child(Object? pNode, String pKey) => pNode is Map<String, dynamic> ? pNode[pKey] : null;

/// Décrit un nœud : une feuille (valeur, valeurs permises, bornes, modifiable) ou, sinon, chacun de
/// ses enfants.
void _describe(Object? pNode, String pPath, List<String> pOut) {
  if (pNode is! Map<String, dynamic>) {
    return;
  }
  final vIsLeaf =
      pNode.containsKey('value') || pNode.containsKey('values') || pNode.containsKey('settable');
  if (!vIsLeaf) {
    for (final vEntry in pNode.entries) {
      _describe(vEntry.value, '$pPath/${vEntry.key}', pOut);
    }

    return;
  }
  final vFacts = <String>[];
  final vValue = pNode['value'];
  if (vValue is String || vValue is num || vValue is bool) {
    vFacts.add('valeur $vValue');
  }
  final vValues = pNode['values'];
  if (vValues is List) {
    vFacts.add('permis ${vValues.whereType<Object>().map((pItem) => '$pItem').join('|')}');
  }
  for (final vKey in const ['minValue', 'maxValue', 'stepValue']) {
    final vBound = pNode[vKey];
    if (vBound is num) {
      vFacts.add('$vKey $vBound');
    }
  }
  final vSettable = pNode['settable'];
  if (vSettable is bool) {
    vFacts.add(vSettable ? 'modifiable' : 'lecture seule');
  }
  pOut.add('$pPath (${vFacts.join(', ')})');
}
