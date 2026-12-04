import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/place_list.dart';
import 'package:home/state/place_list_controller.dart';
import 'package:home/storage/place_list_store.dart';

void main() {
  late MemoryPlaceListStore vStore;
  late PlaceListController vController;

  setUp(() async {
    vStore = MemoryPlaceListStore(const PlaceList(['Salon', 'Cuisine']));
    vController = PlaceListController(vStore);
    await vController.load();
  });

  test('sans fichier, la liste de départ est proposée sans rien écrire', () async {
    final vFresh = PlaceListController(MemoryPlaceListStore());
    await vFresh.load();

    expect(vFresh.list.names, defaultPlaceNames);
  });

  test('chaque changement s\'enregistre et prévient l\'écran', () async {
    var vNotified = 0;
    vController.addListener(() => vNotified++);

    expect(await vController.add('Bureau'), isNull);
    expect(await vController.rename('Bureau', 'Atelier'), isNull);
    await vController.move(2, 0);
    await vController.remove('Cuisine');

    expect(vStore.saved!.names, ['Atelier', 'Salon']);
    expect(vNotified, 4);
  });

  test('un refus ne change rien', () async {
    expect(await vController.add('salon'), PlaceProblem.duplicate);
    expect(await vController.rename('Cave', 'X'), PlaceProblem.unknown);

    expect(vStore.saved!.names, ['Salon', 'Cuisine']);
  });

  test('ensure ajoute un nom manquant et ignore un nom connu ou vide', () async {
    await vController.ensure('Cave');
    await vController.ensure('SALON');
    await vController.ensure(' ');

    expect(vController.list.names, ['Salon', 'Cuisine', 'Cave']);
  });
}
