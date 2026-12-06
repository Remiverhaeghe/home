import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/adaptive_cards.dart';
import 'package:home/ui/help_button.dart';
import 'package:home/ui/search_screen.dart';
import 'package:home/ui/tour_screen.dart';

import '../support/localized.dart';

void main() {
  group('recherche', () {
    var vOpened = <String>[];

    Future<void> open(WidgetTester pTester) async {
      vOpened = [];
      await pTester.pumpWidget(
        localized(
          SearchScreen(
            sensors: [
              SearchItem(
                title: 'Salon',
                subtitle: 'Salon · Rez-de-chaussée',
                words: const ['TP357S (B5D0)'],
                onTap: () => vOpened.add('salon'),
              ),
              SearchItem(title: 'Cave', onTap: () => vOpened.add('cave')),
            ],
            rooms: [SearchItem(title: 'Chambre', onTap: () => vOpened.add('chambre'))],
            screens: [
              SearchItem(
                title: 'Bilan du chauffage',
                icon: Icons.bar_chart,
                onTap: () => vOpened.add('bilan'),
              ),
            ],
          ),
        ),
      );
    }

    testWidgets('sans mot, tout est montré, en deux familles', (pTester) async {
      await open(pTester);

      expect(find.byKey(const Key('search-hit-Salon')), findsOneWidget);
      expect(find.byKey(const Key('search-hit-Cave')), findsOneWidget);
      expect(find.byKey(const Key('search-hit-Bilan du chauffage')), findsOneWidget);
      expect(find.text('Capteurs'), findsOneWidget);
      expect(find.text('Écrans'), findsOneWidget);
    });

    testWidgets('les mots filtrent, sans tenir compte des accents ni du nom d\'origine', (
      pTester,
    ) async {
      await open(pTester);

      await pTester.enterText(find.byKey(const Key('search-field')), 'b5d0');
      await pTester.pump();
      expect(find.byKey(const Key('search-hit-Salon')), findsOneWidget);
      expect(find.byKey(const Key('search-hit-Cave')), findsNothing);
      expect(find.text('Écrans'), findsNothing);

      await pTester.enterText(find.byKey(const Key('search-field')), 'CHAUFFAGE');
      await pTester.pump();
      expect(find.byKey(const Key('search-hit-Bilan du chauffage')), findsOneWidget);
      expect(find.text('Capteurs'), findsNothing);
    });

    testWidgets('les pièces sont une famille à part, et s\'ouvrent', (pTester) async {
      await open(pTester);

      expect(find.text('Pièces'), findsOneWidget);
      await pTester.tap(find.byKey(const Key('search-room-Chambre')));
      expect(vOpened, ['chambre']);

      await pTester.enterText(find.byKey(const Key('search-field')), 'chamb');
      await pTester.pump();
      expect(find.byKey(const Key('search-hit-Cave')), findsNothing);
    });

    testWidgets('toucher un résultat l\'ouvre ; sans résultat, le dit', (pTester) async {
      await open(pTester);

      await pTester.tap(find.byKey(const Key('search-hit-Cave')));
      expect(vOpened, ['cave']);

      await pTester.enterText(find.byKey(const Key('search-field')), 'zzz');
      await pTester.pump();
      expect(find.byKey(const Key('search-none')), findsOneWidget);
    });

    testWidgets('lecteur d\'écran : chaque zone tactile a un nom', (pTester) async {
      final vHandle = pTester.ensureSemantics();
      await open(pTester);

      await expectLater(pTester, meetsGuideline(labeledTapTargetGuideline));
      vHandle.dispose();
    });
  });

  group('aide contextuelle', () {
    testWidgets('chaque écran a son aide, qui s\'ouvre en bas', (pTester) async {
      for (final vTopic in HelpTopic.values) {
        await pTester.pumpWidget(
          localized(
            Scaffold(
              appBar: AppBar(actions: [HelpButton(topic: vTopic)]),
            ),
          ),
        );

        await pTester.tap(find.byKey(Key('help-${vTopic.name}')));
        await pTester.pumpAndSettle();

        expect(find.byKey(const Key('help-body')), findsOneWidget, reason: vTopic.name);
        expect(pTester.widget<Text>(find.byKey(const Key('help-body'))).data, isNotEmpty);
        Navigator.of(pTester.element(find.byType(Scaffold).first)).pop();
        await pTester.pumpAndSettle();
      }
    });

    testWidgets('lecteur d\'écran : le bouton d\'aide a un nom', (pTester) async {
      final vHandle = pTester.ensureSemantics();
      await pTester.pumpWidget(
        localized(
          Scaffold(
            appBar: AppBar(actions: const [HelpButton(topic: HelpTopic.sensors)]),
          ),
        ),
      );

      await expectLater(pTester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(pTester, meetsGuideline(androidTapTargetGuideline));
      vHandle.dispose();
    });
  });

  group('visite guidée', () {
    testWidgets('cinq étapes, avant et après, terminée à la dernière', (pTester) async {
      await pTester.pumpWidget(
        localized(
          Builder(
            builder: (pContext) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push<void>(
                  pContext,
                  MaterialPageRoute(builder: (_) => const TourScreen()),
                ),
                child: const Text('ouvrir'),
              ),
            ),
          ),
        ),
      );
      await pTester.tap(find.text('ouvrir'));
      await pTester.pumpAndSettle();

      expect(find.text('1 sur 5'), findsOneWidget);
      expect(find.text('Tes capteurs'), findsOneWidget);
      expect(find.byKey(const Key('tour-skip')), findsOneWidget);

      for (var vStep = 2; vStep <= 5; vStep++) {
        await pTester.tap(find.byKey(const Key('tour-next')));
        await pTester.pumpAndSettle();
        expect(find.text('$vStep sur 5'), findsOneWidget);
      }

      expect(find.text('Terminer'), findsOneWidget);
      expect(find.byKey(const Key('tour-skip')), findsNothing);

      await pTester.tap(find.byKey(const Key('tour-back')));
      await pTester.pumpAndSettle();
      expect(find.text('4 sur 5'), findsOneWidget);

      await pTester.tap(find.byKey(const Key('tour-next')));
      await pTester.pumpAndSettle();
      await pTester.tap(find.byKey(const Key('tour-next')));
      await pTester.pumpAndSettle();

      expect(find.byType(TourScreen), findsNothing);
    });

    testWidgets('« Passer » ferme la visite', (pTester) async {
      await pTester.pumpWidget(
        localized(
          Builder(
            builder: (pContext) => TextButton(
              onPressed: () => Navigator.push<void>(
                pContext,
                MaterialPageRoute(builder: (_) => const TourScreen()),
              ),
              child: const Text('ouvrir'),
            ),
          ),
        ),
      );
      await pTester.tap(find.text('ouvrir'));
      await pTester.pumpAndSettle();

      await pTester.tap(find.byKey(const Key('tour-skip')));
      await pTester.pumpAndSettle();

      expect(find.byType(TourScreen), findsNothing);
    });

    testWidgets('lecteur d\'écran : chaque bouton de la visite a un nom', (pTester) async {
      final vHandle = pTester.ensureSemantics();
      await pTester.pumpWidget(localized(const TourScreen()));

      await expectLater(pTester, meetsGuideline(labeledTapTargetGuideline));
      vHandle.dispose();
    });
  });

  group('cartes sur deux colonnes', () {
    Future<void> show(WidgetTester pTester, double pWidth) async {
      pTester.view.physicalSize = Size(pWidth, 1200);
      pTester.view.devicePixelRatio = 1;
      addTearDown(pTester.view.reset);
      await pTester.pumpWidget(
        localized(
          Scaffold(
            body: SingleChildScrollView(
              child: AdaptiveCards(
                children: [
                  for (var vIndex = 0; vIndex < 4; vIndex++)
                    Card(key: Key('card-$vIndex'), child: const SizedBox(height: 80)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('sur un téléphone, les cartes sont l\'une sous l\'autre', (pTester) async {
      await show(pTester, 400);

      final vFirst = pTester.getTopLeft(find.byKey(const Key('card-0')));
      final vSecond = pTester.getTopLeft(find.byKey(const Key('card-1')));
      expect(vSecond.dx, vFirst.dx);
      expect(vSecond.dy, greaterThan(vFirst.dy));
    });

    testWidgets('sur une tablette, elles se rangent sur deux colonnes', (pTester) async {
      await show(pTester, 1000);

      final vFirst = pTester.getTopLeft(find.byKey(const Key('card-0')));
      final vSecond = pTester.getTopLeft(find.byKey(const Key('card-1')));
      final vThird = pTester.getTopLeft(find.byKey(const Key('card-2')));
      expect(vSecond.dy, vFirst.dy);
      expect(vSecond.dx, greaterThan(vFirst.dx));
      expect(vThird.dx, vFirst.dx);
      expect(vThird.dy, greaterThan(vFirst.dy));
    });
  });
}
