import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/home_status.dart';
import 'package:home/logic/room_link.dart';
import 'package:home/logic/why_cold.dart';
import 'package:home/ui/dashboard_status_blocks.dart';

import '../support/localized.dart';

void main() {
  testWidgets('le bandeau dit alertes, clims et poêle', (pTester) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: DashboardStatusStrip(
            status: HomeStatus(alerts: 2, climsOn: 1, stoveOn: true, trend: null),
          ),
        ),
      ),
    );

    expect(find.text('2 alertes'), findsOneWidget);
    expect(find.text('1 clim allumée'), findsOneWidget);
    expect(find.text('Poêle allumé'), findsOneWidget);
  });

  testWidgets('sans rien à dire, le bandeau le dit', (pTester) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: DashboardStatusStrip(
            status: HomeStatus(alerts: 0, climsOn: 0, stoveOn: null, trend: null),
          ),
        ),
      ),
    );

    expect(find.textContaining('Rien à signaler'), findsOneWidget);
  });

  testWidgets('la plage de températures des pièces est dans le bandeau', (pTester) async {
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: DashboardStatusStrip(
            status: HomeStatus(
              alerts: 0,
              climsOn: 0,
              stoveOn: null,
              trend: null,
              lowest: 17,
              highest: 22.5,
              mean: 19.8,
            ),
          ),
        ),
      ),
    );

    expect(find.text('17,0 °C à 22,5 °C'), findsOneWidget);
    // Rien d'autre à signaler : le bandeau le dit aussi.
    expect(find.textContaining('Rien à signaler'), findsOneWidget);
  });

  testWidgets('une pièce froide montre sa cause et ouvre sa fiche au toucher', (pTester) async {
    final vLinks = ValueNotifier<RoomRequest?>(null);
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: DashboardColdBlock(
            rooms: const [
              ColdRoom(room: 'Chambre', temp: 17, causes: [ColdFinding(ColdCause.outdoorCold, 12)]),
            ],
            links: vLinks,
          ),
        ),
      ),
    );

    expect(find.textContaining('Chambre · 17'), findsOneWidget);
    expect(find.text('Elle suit de près l\'extérieur.'), findsOneWidget);
    await pTester.tap(find.byKey(const Key('dash-cold-Chambre')));
    expect(vLinks.value?.room, 'Chambre');
  });

  testWidgets('aucune pièce froide : le bloc le dit', (pTester) async {
    await pTester.pumpWidget(
      localized(const Scaffold(body: DashboardColdBlock(rooms: [], links: null))),
    );

    expect(find.text('Aucune pièce sous 19 °C.'), findsOneWidget);
  });
}
