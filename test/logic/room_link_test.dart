import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/room_link.dart';

void main() {
  test('le lien d\'une pièce se relit, accents et espaces compris', () {
    for (final vRoom in ['Salon', 'Salle de bain', 'Chambre d\'amis', 'Cellier ?#1', 'Pièce été']) {
      expect(roomFromLink(roomLink(vRoom)), vRoom);
    }
  });

  test('la route seule que donne Flutter se lit aussi, requête et barre finale ignorées', () {
    expect(roomFromLink('/piece/Salle%20de%20bain'), 'Salle de bain');
    expect(roomFromLink('/piece/Salon?x=1'), 'Salon');
    expect(roomFromLink('/piece/Salon/'), 'Salon');
    expect(roomFromLink('/piece/Salon#haut'), 'Salon');
  });

  test('ce qui n\'est pas un lien de pièce n\'ouvre rien', () {
    expect(roomFromLink(null), isNull);
    expect(roomFromLink('/'), isNull);
    expect(roomFromLink('/autre/Salon'), isNull);
    expect(roomFromLink('/piece/'), isNull);
    expect(roomFromLink('/piece/%20'), isNull);
    expect(roomFromLink('/piece/%E0%A4%A'), isNull);
  });

  test('le lien d\'épinglage porte le nom encodé', () {
    expect(pinLink('Salle de bain'), 'home-pin:///Salle%20de%20bain');
    expect(Uri.parse(pinLink('Salle de bain')).pathSegments.last, 'Salle de bain');
  });

  test('chaque demande est un objet distinct', () {
    final vA = RoomRequest('Salon');
    final vB = RoomRequest('Salon');
    expect(identical(vA, vB), isFalse);
    expect(vA.room, vB.room);
  });
}
