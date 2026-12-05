import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/entry_card.dart';

import '../support/localized.dart';

void main() {
  testWidgets('l\'entrée montre titre, sous-titre et icône, et répond au toucher', (pTester) async {
    var vTaps = 0;
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: EntryCard(
            key: const Key('entree'),
            icon: Icons.info_outline,
            color: Colors.blue,
            title: 'À propos',
            subtitle: 'Version et journaux',
            onTap: () => vTaps++,
          ),
        ),
      ),
    );

    expect(find.text('À propos'), findsOneWidget);
    expect(find.text('Version et journaux'), findsOneWidget);
    expect(find.byIcon(Icons.info_outline), findsOneWidget);

    await pTester.tap(find.byKey(const Key('entree')));

    expect(vTaps, 1);
  });

  testWidgets('sans sous-titre, la ligne reste valide', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: EntryCard(
            icon: Icons.receipt_long_outlined,
            color: Colors.orange,
            title: 'Journaux',
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('Journaux'), findsOneWidget);
  });
}
