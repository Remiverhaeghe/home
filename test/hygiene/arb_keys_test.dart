import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Les clés d'un fichier ARB sont lues comme un objet JSON : une clé en double écrase la première
/// sans prévenir, et l'écran affiche le texte d'une autre fonction. Ce test lit les fichiers ligne
/// à ligne pour voir ce que le décodeur JSON cache.
void main() {
  final vKey = RegExp(r'^  "([^"]+)":');

  for (final vFile in ['lib/l10n/app_fr.arb', 'lib/l10n/app_en.arb']) {
    test('$vFile n\'a aucune clé en double', () {
      final vSeen = <String>{};
      final vDuplicates = <String>[];
      for (final vLine in File(vFile).readAsLinesSync()) {
        final vName = vKey.firstMatch(vLine)?.group(1);
        if (vName != null && !vSeen.add(vName)) {
          vDuplicates.add(vName);
        }
      }

      expect(vDuplicates, isEmpty);
    });
  }

  test('le français et l\'anglais ont les mêmes clés', () {
    Set<String> keys(String pFile) => {
      for (final vLine in File(pFile).readAsLinesSync())
        if (vKey.firstMatch(vLine)?.group(1) case final String vName when !vName.startsWith('@'))
          vName,
    };
    final vFr = keys('lib/l10n/app_fr.arb');
    final vEn = keys('lib/l10n/app_en.arb');

    expect(vFr.difference(vEn), isEmpty, reason: 'clés absentes de app_en.arb');
    expect(vEn.difference(vFr), isEmpty, reason: 'clés absentes de app_fr.arb');
  });
}
