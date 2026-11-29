import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/release_notes.dart';
import 'package:home/logic/whats_new.dart';

void main() {
  const vChangelog = '''
# Changelog

## Non publié

### Ajouté

- Liste des capteurs : **favoris** et tri.
- Historique des commandes.

### Corrigé

- Courbe plate à l'arrondi près.
''';

  final vNotes = latestReleaseNotes(vChangelog);

  test('l\'empreinte d\'une ligne est stable et change avec le texte', () {
    expect(lineFingerprint('Ajouté|Historique'), lineFingerprint('Ajouté|Historique'));
    expect(lineFingerprint('Ajouté|Historique'), isNot(lineFingerprint('Ajouté|Historiques')));
    expect(lineFingerprint(''), 0x811c9dc5);
    expect(lineFingerprint('é'), lessThanOrEqualTo(0xffffffff));
  });

  test('au premier lancement, rien n\'est annoncé', () {
    expect(unseenLines(vNotes, null), isEmpty);
  });

  test('tout est connu après avoir tout vu, et une ligne ajoutée devient nouvelle', () {
    final vSeen = allFingerprints(vNotes);

    expect(vSeen, hasLength(3));
    expect(unseenLines(vNotes, vSeen), isEmpty);

    final vLater = latestReleaseNotes('$vChangelog- Thème horaire.\n');
    final vNew = unseenLines(vLater, vSeen);

    expect(vNew.single.section, 'Corrigé');
    expect(vNew.single.text, 'Thème horaire.');
  });

  test('une ligne vue dans une autre rubrique compte comme nouvelle', () {
    final vSeen = allFingerprints(vNotes);
    final vMoved = latestReleaseNotes('''
## Non publié

### Changé

- Historique des commandes.
''');

    expect(unseenLines(vMoved, vSeen), hasLength(1));
  });

  test('le fichier garde les empreintes vues, un fichier abîmé revient à un premier lancement', () {
    final vSeen = allFingerprints(vNotes);

    expect(parseSeenNews(seenNewsJson(vSeen)), vSeen);
    expect(parseSeenNews('pas du json'), isNull);
    expect(parseSeenNews('{"version":2,"seen":[1]}'), isNull);
    expect(parseSeenNews('{"version":1,"seen":[1,"x",2]}'), {1, 2});
  });
}
