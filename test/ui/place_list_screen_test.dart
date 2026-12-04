import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/place_list.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/house_plan_controller.dart';
import 'package:home/state/place_list_controller.dart';
import 'package:home/storage/house_plan_store.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/place_list_store.dart';
import 'package:home/ui/house_screen.dart';
import 'package:home/ui/place_list_scope.dart';
import 'package:home/ui/place_list_screen.dart';

import '../support/localized.dart';

void main() {
  late MemoryPlaceListStore vStore;
  late PlaceListController vList;
  late HouseController vHouse;
  late HousePlanController vPlan;

  Future<void> open(WidgetTester pTester) async {
    pTester.view.physicalSize = const Size(800, 1800);
    pTester.view.devicePixelRatio = 1;
    addTearDown(pTester.view.reset);
    vStore = MemoryPlaceListStore(const PlaceList(['Salon', 'Cuisine']));
    vList = PlaceListController(vStore);
    await vList.load();
    vHouse = HouseController(
      MemoryHouseStore(const House(places: {'a': SensorPlace(room: 'Salon', floor: 0, area: 20)})),
    );
    await vHouse.load();
    vPlan = HousePlanController(MemoryHousePlanStore());
    await vPlan.load(seed: vHouse.house);
    await pTester.pumpWidget(
      localized(PlaceListScreen(controller: vList, house: vHouse, plan: vPlan)),
    );
  }

  testWidgets('la liste montre les lieux et le nombre de capteurs de chacun', (pTester) async {
    await open(pTester);

    expect(find.text('Salon'), findsOneWidget);
    expect(find.text('1 capteur'), findsOneWidget);
    expect(find.text('aucun capteur'), findsOneWidget);
  });

  testWidgets('ajouter un lieu, un doublon est refusé', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('place-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('place-name-field')), 'Bureau');
    await pTester.tap(find.byKey(const Key('place-name-save')));
    await pTester.pumpAndSettle();
    expect(vList.list.names, ['Salon', 'Cuisine', 'Bureau']);

    await pTester.tap(find.byKey(const Key('place-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('place-name-field')), 'salon');
    await pTester.tap(find.byKey(const Key('place-name-save')));
    await pTester.pumpAndSettle();
    expect(find.text('Ce lieu est déjà dans la liste.'), findsOneWidget);
  });

  testWidgets('renommer un lieu le change aussi sur les capteurs et le plan', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('place-row-Salon')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('place-name-field')), 'Séjour');
    await pTester.tap(find.byKey(const Key('place-name-save')));
    await pTester.pumpAndSettle();

    expect(vList.list.names.first, 'Séjour');
    expect(vHouse.house.places['a']!.room, 'Séjour');
    expect(vPlan.plan.roomNamed('Séjour'), isNotNull);
    expect(vPlan.plan.roomNamed('Salon'), isNull);
  });

  testWidgets('retirer un lieu ne touche pas aux capteurs', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('place-delete-Salon')));
    await pTester.pumpAndSettle();

    expect(vList.list.names, ['Cuisine']);
    expect(vHouse.house.places['a']!.room, 'Salon');
    expect(find.textContaining('Retiré de la liste seulement'), findsOneWidget);
  });

  testWidgets('remettre la liste de départ', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('place-defaults')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('plan-confirm')));
    await pTester.pumpAndSettle();

    expect(vList.list.names, defaultPlaceNames);
  });

  testWidgets('l\'emplacement d\'un capteur propose les lieux et ajoute un nom nouveau', (
    pTester,
  ) async {
    await open(pTester);
    SensorPlace? vResult;
    await pTester.pumpWidget(
      localized(
        PlaceListScope(
          controller: vList,
          child: Builder(
            builder: (pContext) => TextButton(
              onPressed: () async => vResult = await editPlace(pContext, const SensorPlace()),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      ),
    );

    await pTester.tap(find.text('ouvrir'));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.widgetWithText(TextField, 'Pièce'), 'cu');
    await pTester.pumpAndSettle();
    expect(find.byKey(const Key('room-option-Cuisine')), findsOneWidget);
    await pTester.tap(find.byKey(const Key('room-option-Cuisine')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pumpAndSettle();
    expect(vResult!.room, 'Cuisine');

    await pTester.tap(find.text('ouvrir'));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.widgetWithText(TextField, 'Pièce'), 'Cave');
    await pTester.pumpAndSettle();
    expect(find.text('Nouveau lieu, ajouté à la liste.'), findsOneWidget);
    await pTester.tap(find.text('Enregistrer'));
    await pTester.pumpAndSettle();

    expect(vResult!.room, 'Cave');
    expect(vList.list.names, ['Salon', 'Cuisine', 'Cave']);
  });

  testWidgets('une pièce utilisée mais hors liste se propose à l\'ajout', (pTester) async {
    await open(pTester);
    expect(find.byKey(const Key('place-unlisted')), findsNothing);

    await vHouse.setPlace('b', const SensorPlace(room: 'Cave', floor: -1));
    await pTester.pump();
    expect(find.byKey(const Key('place-unlisted-Cave')), findsOneWidget);

    await pTester.tap(find.byKey(const Key('place-unlisted-Cave')));
    await pTester.pumpAndSettle();

    expect(vList.list.names, ['Salon', 'Cuisine', 'Cave']);
    expect(find.byKey(const Key('place-unlisted')), findsNothing);
  });
}
