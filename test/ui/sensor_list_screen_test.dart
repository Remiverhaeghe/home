import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/reading.dart';
import 'package:home/logic/sensor_list.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/list_prefs_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/list_prefs_store.dart';
import 'package:home/storage/sensor_store.dart';
import 'package:home/ui/sensors_screen.dart';

import '../support/localized.dart';

void main() {
  Sensor sensor(String pName, double pTemp, {int pAgeDays = 30}) => Sensor(
    name: pName,
    readings: [
      Reading(
        at: DateTime.now().subtract(Duration(days: pAgeDays)),
        temp: pTemp,
        humidity: 50,
      ),
      Reading(at: DateTime.now().subtract(const Duration(hours: 1)), temp: pTemp, humidity: 50),
    ],
  );

  Future<(ListPrefsController, MemoryListPrefsStore)> open(
    WidgetTester pTester, {
    ListPrefs pPrefs = const ListPrefs(),
  }) async {
    pTester.view.physicalSize = const Size(1080, 4000);
    pTester.view.devicePixelRatio = 2;
    addTearDown(pTester.view.reset);
    final vSensors = SensorsController(
      MemorySensorStore([
        sensor('salon', 21),
        sensor('chambre', 17),
        sensor('neuf', 19, pAgeDays: 1),
      ]),
    );
    await vSensors.load();
    final vHouse = HouseController(
      MemoryHouseStore(
        const House(
          places: {
            'salon': SensorPlace(room: 'Salon', floor: 0),
            'chambre': SensorPlace(room: 'Chambre', floor: 1),
          },
        ),
      ),
    );
    await vHouse.load();
    final vStore = MemoryListPrefsStore(pPrefs);
    final vList = ListPrefsController(vStore);
    await vList.load();
    await pTester.pumpWidget(
      localized(SensorsScreen(controller: vSensors, houseController: vHouse, listPrefs: vList)),
    );
    await pTester.pumpAndSettle();

    return (vList, vStore);
  }

  testWidgets('sans réglage de liste, aucune étoile ni bouton d\'affichage', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 4000);
    pTester.view.devicePixelRatio = 2;
    addTearDown(pTester.view.reset);
    final vSensors = SensorsController(MemorySensorStore([sensor('salon', 21)]));
    await vSensors.load();

    await pTester.pumpWidget(localized(SensorsScreen(controller: vSensors)));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('list-options')), findsNothing);
    expect(find.byKey(const Key('favorite-salon')), findsNothing);
  });

  testWidgets('une étoile met le capteur en favori, en tête de liste, et le fichier le garde', (
    pTester,
  ) async {
    final (_, vStore) = await open(pTester);

    await pTester.tap(find.byKey(const Key('favorite-chambre')));
    await pTester.pumpAndSettle();

    expect(vStore.saved.favorites, {'chambre'});
    expect(find.text('Favoris'), findsOneWidget);
    final vFavoriteTop = pTester.getTopLeft(find.byKey(const Key('favorite-chambre'))).dy;
    final vSalonTop = pTester.getTopLeft(find.byKey(const Key('favorite-salon'))).dy;
    expect(vFavoriteTop, lessThan(vSalonTop));
  });

  testWidgets('un capteur nouveau est signalé, et « Les voir » ne garde que lui', (pTester) async {
    await open(pTester);

    expect(find.textContaining('1 nouveau capteur n\'est pas rangé'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('fresh-show')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('favorite-neuf')), findsOneWidget);
    expect(find.byKey(const Key('favorite-salon')), findsNothing);
    expect(find.byKey(const Key('fresh-sensors')), findsNothing);
  });

  testWidgets('un filtre sans résultat le dit et se lève d\'un bouton', (pTester) async {
    await open(pTester, pPrefs: const ListPrefs(filter: ListFilter.favorites));

    expect(find.byKey(const Key('list-empty-filter')), findsOneWidget);

    await pTester.tap(find.byKey(const Key('list-clear-filter')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('favorite-salon')), findsOneWidget);
  });

  testWidgets('la feuille d\'affichage change le tri et le regroupement', (pTester) async {
    final (vList, vStore) = await open(pTester);

    await pTester.tap(find.byKey(const Key('sensors-more')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('list-options')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('sort-warmest')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('list-grouped')));
    await pTester.pumpAndSettle();

    expect(vList.prefs.sort, ListSort.warmest);
    expect(vList.prefs.grouped, isFalse);
    expect(vStore.saved.sort, ListSort.warmest);

    await pTester.tap(find.byKey(const Key('list-reset')));
    await pTester.pumpAndSettle();

    expect(vList.prefs.isCustom, isFalse);
  });
}
