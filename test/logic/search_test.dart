import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/search.dart';

void main() {
  test('minuscules, sans accents, espaces ramenés à un', () {
    expect(normalizeSearch('  Salle  de BAIN '), 'salle de bain');
    expect(normalizeSearch('Étage à côté, cœur'), 'etage a cote, coeur');
  });

  test('chaque mot doit se trouver quelque part, dans n\'importe quel champ', () {
    final vFields = ['Chambre des enfants', 'TP357S (B5D0)', 'Premier étage'];

    expect(searchMatches('chambre', vFields), isTrue);
    expect(searchMatches('CHAMBRE etage', vFields), isTrue);
    expect(searchMatches('b5d0 enfants', vFields), isTrue);
    expect(searchMatches('chambre cave', vFields), isFalse);
  });

  test('les accents ne gênent pas, d\'un côté comme de l\'autre', () {
    expect(searchMatches('etage', ['Premier étage']), isTrue);
    expect(searchMatches('étage', ['Premier etage']), isTrue);
  });

  test('une recherche vide correspond à tout, un champ vide à rien', () {
    expect(searchMatches('', ['a']), isTrue);
    expect(searchMatches('   ', const []), isTrue);
    expect(searchMatches('a', const []), isFalse);
  });
}
