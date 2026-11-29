/// Nouveautés depuis la dernière visite. Le CHANGELOG ne porte pas de numéro de version (sa tête
/// est « Non publié ») : une ligne est dite nouvelle quand son empreinte n'a pas encore été vue.
library;

import 'dart:convert';

import 'release_notes.dart';

/// Une ligne du CHANGELOG et sa rubrique.
class NewsLine {
  const NewsLine({required this.section, required this.text});

  final String section;
  final String text;
}

/// Empreinte FNV-1a sur 32 bits : stable d'un lancement à l'autre, sans dépendance.
int lineFingerprint(String pText) {
  var rHash = 0x811c9dc5;
  for (final vUnit in pText.codeUnits) {
    rHash = ((rHash ^ vUnit) * 0x01000193) & 0xffffffff;
  }

  return rHash;
}

List<NewsLine> _lines(ReleaseNotes pNotes) => [
  for (final vEntry in pNotes.sections.entries)
    for (final vText in vEntry.value) NewsLine(section: vEntry.key, text: vText),
];

/// Empreintes de toutes les lignes des notes.
Set<int> allFingerprints(ReleaseNotes pNotes) => {
  for (final vLine in _lines(pNotes)) lineFingerprint('${vLine.section}|${vLine.text}'),
};

/// Les lignes pas encore vues. Au premier lancement ([pSeen] nul), il n'y a rien à annoncer : tout
/// ce que contient l'appli est nouveau pour la personne.
List<NewsLine> unseenLines(ReleaseNotes pNotes, Set<int>? pSeen) {
  if (pSeen == null) {
    return [];
  }

  return [
    for (final vLine in _lines(pNotes))
      if (!pSeen.contains(lineFingerprint('${vLine.section}|${vLine.text}'))) vLine,
  ];
}

/// Fichier `nouveautes-vues.json`, version 1.
String seenNewsJson(Set<int> pSeen) => jsonEncode({'version': 1, 'seen': pSeen.toList()..sort()});

/// Relit le fichier ; nul quand il n'existe pas ou qu'il est abîmé (donc comme un premier lancement).
Set<int>? parseSeenNews(String pText) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return null;
  }
  final vSeen = vRoot is Map<String, dynamic> && vRoot['version'] == 1 ? vRoot['seen'] : null;
  if (vSeen is! List) {
    return null;
  }

  return {...vSeen.whereType<int>()};
}
