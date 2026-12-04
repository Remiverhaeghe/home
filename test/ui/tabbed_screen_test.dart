import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/screen_frame.dart';
import 'package:home/ui/tabbed_screen.dart';

import '../support/localized.dart';

void main() {
  testWidgets('un écran hôte réunit deux écrans sous un titre et change d\'onglet', (
    pTester,
  ) async {
    await pTester.pumpWidget(
      localized(
        const TabbedScreen(
          title: 'Chronologie de la maison',
          tabs: [('Chronologie', Text('contenu un')), ('Commandes', Text('contenu deux'))],
        ),
      ),
    );

    expect(find.text('Chronologie de la maison'), findsOneWidget);
    expect(find.text('contenu un'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('tab-Commandes')));
    await pTester.pumpAndSettle();

    expect(find.text('contenu deux'), findsOneWidget);
  });

  testWidgets('un écran rangé en onglet garde les actions de sa barre', (pTester) async {
    var vTapped = false;
    await pTester.pumpWidget(
      localized(
        screenFrame(
          embedded: true,
          appBar: AppBar(
            title: const Text('Titre perdu'),
            actions: [
              IconButton(
                key: const Key('action'),
                icon: const Icon(Icons.delete_outline),
                onPressed: () => vTapped = true,
              ),
            ],
          ),
          body: const Text('corps'),
        ),
      ),
    );

    expect(find.text('Titre perdu'), findsNothing);
    expect(find.text('corps'), findsOneWidget);
    await pTester.tap(find.byKey(const Key('action')));
    expect(vTapped, isTrue);
  });

  testWidgets('hors onglet, l\'écran garde sa barre et son titre', (pTester) async {
    await pTester.pumpWidget(
      localized(
        screenFrame(
          embedded: false,
          appBar: AppBar(title: const Text('Titre')),
          body: const Text('corps'),
        ),
      ),
    );

    expect(find.text('Titre'), findsOneWidget);
    expect(find.text('corps'), findsOneWidget);
  });
}
