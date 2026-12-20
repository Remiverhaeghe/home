import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/expandable_text.dart';

void main() {
  const vLong =
      'Un texte volontairement long pour dépasser deux lignes dans une colonne étroite, afin de '
      'vérifier qu\'il se replie d\'abord puis se déplie au toucher, sans jamais disparaître de '
      'l\'arbre des widgets.';

  testWidgets('deux lignes d\'abord, tout le texte au toucher', (pTester) async {
    await pTester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SizedBox(width: 200, child: ExpandableText(vLong))),
      ),
    );

    Text text() => pTester.widget<Text>(find.text(vLong));

    expect(text().maxLines, 2);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);

    await pTester.tap(find.byType(ExpandableText));
    await pTester.pump();

    expect(text().maxLines, isNull);
    expect(find.byIcon(Icons.expand_less), findsOneWidget);

    await pTester.tap(find.byType(ExpandableText));
    await pTester.pump();

    expect(text().maxLines, 2);
  });
}
