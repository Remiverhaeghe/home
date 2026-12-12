import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/room_icons.dart';
import 'package:home/state/room_icons_controller.dart';
import 'package:home/storage/label_store.dart';

void main() {
  test('le nom d\'une pièce évoque son icône, accents et casse ignorés', () {
    expect(guessRoomIcon('Salon'), RoomIconKey.living);
    expect(guessRoomIcon('Séjour'), RoomIconKey.living);
    expect(guessRoomIcon('cuisine'), RoomIconKey.kitchen);
    expect(guessRoomIcon('Entrée'), RoomIconKey.hall);
    expect(guessRoomIcon('SALLE DE BAIN'), RoomIconKey.bathroom);
    expect(guessRoomIcon('Salle à manger'), RoomIconKey.dining);
    expect(guessRoomIcon('Buanderie'), RoomIconKey.laundry);
  });

  test('une chambre d\'enfant passe avant la chambre', () {
    expect(guessRoomIcon('Chambre des enfants'), RoomIconKey.kids);
    expect(guessRoomIcon('Chambre parent'), RoomIconKey.bedroom);
  });

  test('un nom inconnu donne l\'icône par défaut', () {
    expect(guessRoomIcon('Pièce 7'), RoomIconKey.other);
  });

  test('chaque clé se retrouve par son nom, un nom inconnu donne null', () {
    for (final vKey in RoomIconKey.values) {
      expect(roomIconKeyOf(vKey.name), vKey);
    }
    expect(roomIconKeyOf('nimporte'), isNull);
    expect(roomIconKeyOf(null), isNull);
  });

  test('un choix remplace l\'icône devinée, et se retire', () async {
    final vStore = MemoryLabelStore();
    final vIcons = RoomIconsController(vStore);

    expect(vIcons.iconOf('Salon'), RoomIconKey.living);
    await vIcons.choose('Salon', RoomIconKey.library);
    expect(vIcons.iconOf('salon'), RoomIconKey.library);
    expect(vIcons.chosenOf('Salon'), RoomIconKey.library);
    expect(vStore.saved, {'salon': 'library'});

    await vIcons.choose('Salon', null);
    expect(vIcons.iconOf('Salon'), RoomIconKey.living);
    expect(vStore.saved, isEmpty);
  });

  test('les choix se relisent au chargement', () async {
    final vIcons = RoomIconsController(MemoryLabelStore({'bureau': 'gym', 'x': 'nimporte'}));
    await vIcons.load();

    expect(vIcons.iconOf('Bureau'), RoomIconKey.gym);
    expect(vIcons.iconOf('x'), RoomIconKey.other);
  });
}
