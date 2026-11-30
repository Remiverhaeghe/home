import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/daikin.dart';

void main() {
  test('la lecture d\'essai ne demande que de lire, jamais d\'écrire', () {
    expect(daikinMultireqProbe, contains('"op":2'));
    expect(daikinMultireqProbe, isNot(contains('"op":3')));
  });

  test('la réponse ne garde que les chemins et les codes, aucune valeur', () {
    final vNote = daikinMultireqNote(
      200,
      '{"responses":[{"fr":"/dsiot/edge/adr_0100.dgc_status","rsc":2000,'
      '"pc":{"ssid":"MaisonWifi","mac":"A408EA11B2C3"}},'
      '{"fr":"/dsiot/edge.adp_i","rsc":2000},"texte"]}',
    );

    expect(vNote, contains('code 200'));
    expect(vNote, contains('/dsiot/edge/adr_0100.dgc_status (rsc 2000)'));
    expect(vNote, contains('/dsiot/edge.adp_i (rsc 2000)'));
    expect(vNote, isNot(contains('MaisonWifi')));
    expect(vNote, isNot(contains('A408EA11B2C3')));
  });

  test('sans réponse, hors JSON, sans liste ou liste vide, la note le dit', () {
    expect(daikinMultireqNote(null, ''), 'API récente : sans réponse');
    expect(daikinMultireqNote(404, '<html>'), contains('n\'est pas du JSON'));
    expect(daikinMultireqNote(200, '{"a":1}'), contains('sans liste de réponses'));
    expect(daikinMultireqNote(200, '[1]'), contains('sans liste de réponses'));
    expect(daikinMultireqNote(200, '{"responses":[]}'), contains('aucune réponse'));
  });

  test('un chemin qui contient un identifiant long est masqué', () {
    final vNote = daikinMultireqNote(200, '{"responses":[{"fr":"/x/A408EA11B2C3","rsc":4040}]}');

    expect(vNote, isNot(contains('A408EA11B2C3')));
    expect(vNote, contains('rsc 4040'));
  });
}
