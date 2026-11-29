/// Recherche dans l'appli : on tape quelques mots, sans se soucier des accents ni des majuscules,
/// et chaque mot doit se retrouver quelque part dans l'élément (nom, pièce, titre d'écran).
library;

const _accents = {
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'î': 'i',
  'ï': 'i',
  'ô': 'o',
  'ö': 'o',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ç': 'c',
  'œ': 'oe',
  'ÿ': 'y',
};

/// Minuscules, sans accents, espaces d'un seul tenant.
String normalizeSearch(String pText) {
  final vBuffer = StringBuffer();
  for (final vChar in pText.toLowerCase().split('')) {
    vBuffer.write(_accents[vChar] ?? vChar);
  }

  return vBuffer.toString().trim().replaceAll(RegExp(r'\s+'), ' ');
}

/// Vrai quand chaque mot de [pQuery] se trouve dans l'un des [pFields]. Une recherche vide
/// correspond à tout.
bool searchMatches(String pQuery, Iterable<String> pFields) {
  final vWords = normalizeSearch(pQuery).split(' ').where((pWord) => pWord.isNotEmpty);
  final vFields = [for (final vField in pFields) normalizeSearch(vField)];

  return vWords.every((pWord) => vFields.any((pField) => pField.contains(pWord)));
}
