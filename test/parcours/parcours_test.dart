import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/app.dart';
import 'package:home/state/house_controller.dart';
import 'package:home/state/site_budget_controller.dart';
import 'package:home/state/sensors_controller.dart';
import 'package:home/storage/house_store.dart';
import 'package:home/storage/site_budget_store.dart';
import 'package:home/storage/sensor_store.dart';

import '../captures/demo.dart';
import '../support/menu.dart';

/// Parcours de bout en bout sur la maison fictive, avec l'appli entière (`HomeApp`) : chaque étape
/// passe par les boutons et les menus que l'utilisateur touche, pas par un écran isolé.
void main() {
  Future<void> openApp(WidgetTester pTester) async {
    pTester.view.physicalSize = const Size(1080, 2340);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vSensors = SensorsController(MemorySensorStore(demoSensors()));
    await vSensors.load();
    final vHouse = HouseController(MemoryHouseStore(demoHouse()));
    await vHouse.load();
    await pTester.pumpWidget(HomeApp(startTab: 1, controller: vSensors, houseController: vHouse));
    await pTester.pumpAndSettle();
  }

  testWidgets('chercher un capteur, ouvrir sa fiche, revenir à la liste', (pTester) async {
    await openApp(pTester);

    await pTester.tap(find.byTooltip('Rechercher'));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('search-field')), 'salon');
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('search-hit-Salon')));
    await pTester.pumpAndSettle();

    // Fiche haute : le bouton des analyses doit être construit et entièrement à l'écran.
    pTester.view.physicalSize = const Size(1080, 4200);
    await pTester.pumpAndSettle();
    await pTester.scrollUntilVisible(find.text('Plus d\'analyses'), 300);
    await pTester.tap(find.text('Plus d\'analyses'));
    await pTester.pumpAndSettle();

    expect(find.text('Tendances'), findsWidgets);

    await goBack(pTester);

    expect(find.byTooltip('Rechercher'), findsOneWidget);
  });

  testWidgets('la visite guidée se parcourt jusqu\'au bout puis ferme', (pTester) async {
    await openApp(pTester);

    await openMenuEntry(pTester, 'Visite guidée');
    expect(find.byKey(const Key('tour-position')), findsOneWidget);

    final vPositions = <String>[];
    for (
      var vTap = 0;
      vTap < 8 && find.byKey(const Key('tour-position')).evaluate().isNotEmpty;
      vTap++
    ) {
      vPositions.add(pTester.widget<Text>(find.byKey(const Key('tour-position'))).data!);
      // Le bouton est actionné directement : sur la maison fictive, un voile de la visite masque son centre
      pTester.widget<FilledButton>(find.byKey(const Key('tour-next'))).onPressed!();
      await pTester.pumpAndSettle();
    }

    expect(vPositions, ['1 sur 5', '2 sur 5', '3 sur 5', '4 sur 5', '5 sur 5']);
    expect(find.byKey(const Key('tour-position')), findsNothing);
    await pTester.tap(find.byKey(const Key('tab-sensors')));
    await pTester.pumpAndSettle();
    expect(find.byTooltip('Rechercher'), findsOneWidget);
  });

  testWidgets('une pièce se trouve par le menu, l\'aide d\'un écran s\'ouvre', (pTester) async {
    await openApp(pTester);

    await pTester.tap(find.byKey(const Key('tab-rooms')));
    await pTester.pumpAndSettle();

    expect(find.text('Les pièces'), findsWidgets);

    await pTester.tap(find.byKey(const Key('tab-sensors')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('sensors-more')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('help-sensors')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('help-body')), findsOneWidget);
  });

  testWidgets('une dépense de chantier se saisit depuis la fiche d\'une pièce', (pTester) async {
    pTester.view.physicalSize = const Size(1080, 6000);
    pTester.view.devicePixelRatio = 3;
    addTearDown(pTester.view.reset);
    final vSensors = SensorsController(MemorySensorStore(demoSensors()));
    await vSensors.load();
    final vHouse = HouseController(MemoryHouseStore(demoHouse()));
    await vHouse.load();
    final vStore = MemorySiteBudgetStore();
    final vBudget = SiteBudgetController(vStore);
    await vBudget.load();
    await pTester.pumpWidget(
      HomeApp(startTab: 1, controller: vSensors, houseController: vHouse, budget: vBudget),
    );
    await pTester.pumpAndSettle();

    await pTester.tap(find.byKey(const Key('tab-rooms')));
    await pTester.pumpAndSettle();
    await pTester.scrollUntilVisible(
      find.byKey(const Key('room-Salon')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await pTester.ensureVisible(find.byKey(const Key('room-Salon')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('room-Salon')));
    await pTester.pumpAndSettle();
    await pTester.ensureVisible(find.byKey(const Key('budget-add')));
    await pTester.tap(find.byKey(const Key('budget-add')));
    await pTester.pumpAndSettle();
    await pTester.enterText(find.byKey(const Key('budget-label')), 'Plinthes');
    await pTester.enterText(find.byKey(const Key('budget-amount')), '85');
    await pTester.tap(find.byKey(const Key('budget-save')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('budget-total')), findsOneWidget);
    expect(find.textContaining('85,00'), findsWidgets);
    expect(vStore.saved.items.single.room, 'Salon');

    await goBack(pTester);
    await pTester.tap(find.byKey(const Key('tab-sensors')));
    await pTester.pumpAndSettle();

    expect(find.byTooltip('Rechercher'), findsOneWidget);
  });

  /// Lien reçu pendant que l'appli est ouverte : on appelle l'observateur de l'appli, ce que fait
  /// Flutter à la réception du message de navigation d'Android.
  Future<void> pushLink(WidgetTester pTester, String pUri) async {
    final vObserver = pTester.state(find.byType(HomeApp)) as WidgetsBindingObserver;
    await vObserver.didPushRouteInformation(RouteInformation(uri: Uri.parse(pUri)));
  }

  testWidgets('un lien de pièce ouvre sa fiche, une pièce inconnue ne fait rien', (pTester) async {
    await openApp(pTester);

    await pushLink(pTester, 'home:///piece/Pi%C3%A8ce%20inconnue');
    await pTester.pumpAndSettle();
    expect(find.byTooltip('Rechercher'), findsOneWidget);

    await pushLink(pTester, 'home:///piece/Salle%20de%20bain');
    await pTester.pumpAndSettle();

    expect(find.textContaining('Salle de bain'), findsWidgets);
    expect(find.byKey(const Key('sheet-now')), findsOneWidget);

    await goBack(pTester);

    expect(find.byTooltip('Rechercher'), findsOneWidget);
  });
}
