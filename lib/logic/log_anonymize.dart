/// Journal prêt à être partagé : adresses IP, identifiants de capteur (adresses Bluetooth) et
/// noms de pièces ou de capteurs remplacés par des repères neutres, pour qu'un signalement ne
/// situe ni la maison ni ses occupants.
String anonymizeLog(String pText, {List<String> pNames = const []}) {
  var rText = pText;
  final vLabels = <String, String>{};
  for (final vName in pNames) {
    if (vName.trim().length >= 3) {
      vLabels.putIfAbsent(vName.trim().toLowerCase(), () => 'pièce ${vLabels.length + 1}');
    }
  }
  // Les noms les plus longs d'abord, pour qu'un nom contenu dans un autre ne le coupe pas.
  final vNames = vLabels.keys.toList()..sort((pA, pB) => pB.length.compareTo(pA.length));
  for (final vName in vNames) {
    rText = rText.replaceAll(RegExp(RegExp.escape(vName), caseSensitive: false), vLabels[vName]!);
  }
  rText = rText.replaceAll(
    RegExp(r'\b[0-9A-Fa-f]{2}(?:[:-][0-9A-Fa-f]{2}){5}\b'),
    'capteur',
  );
  rText = rText.replaceAll(RegExp(r'\b\d{1,3}\.\d{1,3}\.(?:\d{1,3}|x)\.\d{1,3}\b'), 'adresse');

  return rText;
}
