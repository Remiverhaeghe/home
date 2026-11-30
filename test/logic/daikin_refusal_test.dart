import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/daikin.dart';

void main() {
  test('un refus du module dit le code, les en-têtes utiles, la réponse et les ports', () {
    final vNote = daikinRefusalNote(
      403,
      {'server': 'Daikin', 'set-cookie': 'secret', 'content-type': 'text/plain'},
      '  HTTP_FORBIDDEN \n',
      pOpenPorts: [80, 443],
      pMultireqCode: 404,
    );

    expect(vNote, contains('code 403'));
    expect(vNote, contains('server=Daikin, content-type=text/plain'));
    expect(vNote, isNot(contains('secret')));
    expect(vNote, contains('« HTTP_FORBIDDEN »'));
    expect(vNote, contains('ports ouverts : 80, 443'));
    expect(vNote, contains('/dsiot/multireq : 404'));
  });

  test('sans rien d\'utile, la note le dit', () {
    final vNote = daikinRefusalNote(403, {}, '');

    expect(vNote, contains('aucun utile'));
    expect(vNote, contains('réponse : vide'));
    expect(vNote, contains('ports ouverts : aucun'));
    expect(vNote, contains('sans réponse'));
  });

  test('un identifiant ou une adresse MAC est masqué et une longue réponse raccourcie', () {
    final vNote = daikinRefusalNote(
      200,
      {},
      'id=0123456789ABCDEF mac=A0B1C2D3E4F5 ${'x' * 200}',
    );

    expect(vNote, isNot(contains('0123456789ABCDEF')));
    expect(vNote, isNot(contains('A0B1C2D3E4F5')));
    expect(vNote, contains('…'));
    expect(vNote.length, lessThan(300));
  });

  test('un 403 est expliqué à l\'utilisateur, les autres codes restent bruts', () {
    expect(daikinCodeReason(403), contains('demande une clé'));
    expect(daikinCodeReason(404), 'code 404');
  });
}
