import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_rooms.dart';

void main() {
  String? roomOf(String pName) => switch (pName) {
    'a' || 'c' => 'Salon',
    'b' => 'Chambre',
    _ => null,
  };

  test('les clims d\'une même pièce se suivent, dans l\'ordre d\'apparition', () {
    final vGroups = groupByRoom(['a', 'b', 'c'], roomOf);

    expect(vGroups.map((pG) => pG.room), ['Salon', 'Chambre']);
    expect(vGroups.first.items, ['a', 'c']);
  });

  test('une clim sans pièce reste seule et sans titre', () {
    final vGroups = groupByRoom(['x', 'a', 'y'], roomOf);

    expect(vGroups.map((pG) => pG.room), [null, 'Salon', null]);
    expect(vGroups.map((pG) => pG.items.length), [1, 1, 1]);
  });

  test('sans clim, aucun groupe', () {
    expect(groupByRoom(<String>[], roomOf), isEmpty);
  });
}
