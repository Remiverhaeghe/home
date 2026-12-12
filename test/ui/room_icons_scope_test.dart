import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/room_icons.dart';
import 'package:home/state/room_icons_controller.dart';
import 'package:home/storage/label_store.dart';
import 'package:home/ui/room_icons_scope.dart';

import '../support/localized.dart';

void main() {
  Future<RoomIconsController> open(WidgetTester pTester) async {
    final vIcons = RoomIconsController(MemoryLabelStore());
    await pTester.pumpWidget(
      localized(
        RoomIconsScope(
          controller: vIcons,
          child: Builder(
            builder: (pContext) => Scaffold(
              body: Column(
                children: [
                  const RoomIcon('Salon'),
                  TextButton(
                    key: const Key('open-picker'),
                    onPressed: () => showRoomIconPicker(pContext, 'Salon'),
                    child: const Text('choisir'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return vIcons;
  }

  testWidgets('sans choix, l\'icône vient du nom', (pTester) async {
    await open(pTester);

    expect(find.byIcon(Icons.weekend_outlined), findsOneWidget);
  });

  testWidgets('le sélecteur change l\'icône puis revient à celle du nom', (pTester) async {
    final vIcons = await open(pTester);

    await pTester.tap(find.byKey(const Key('open-picker')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('room-icon-library')));
    await pTester.pumpAndSettle();

    expect(vIcons.iconOf('Salon'), RoomIconKey.library);
    expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);

    await pTester.tap(find.byKey(const Key('open-picker')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('room-icon-auto')));
    await pTester.pumpAndSettle();

    expect(vIcons.chosenOf('Salon'), isNull);
    expect(find.byIcon(Icons.weekend_outlined), findsOneWidget);
  });

  testWidgets('sans portée, l\'icône est quand même celle du nom', (pTester) async {
    await pTester.pumpWidget(localized(const Scaffold(body: RoomIcon('Cuisine'))));

    expect(find.byIcon(Icons.kitchen_outlined), findsOneWidget);
  });
}
