import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/release_notes.dart';
import 'package:home/logic/whats_new.dart';
import 'package:home/storage/seen_news_store.dart';
import 'package:home/ui/whats_new_card.dart';

import '../support/localized.dart';

void main() {
  const vOld = '''
## Non publié

### Ajouté

- Une ancienne fonction.
''';
  const vNew = '''
## Non publié

### Ajouté

- Une ancienne fonction.
- Une fonction toute neuve.
- Une autre.
- Encore une.
- Et une quatrième.
- Et une cinquième.
- Et une sixième.
''';

  Widget card(MemorySeenNewsStore pStore, String pChangelog) => localized(
    Scaffold(
      body: WhatsNewCard(store: pStore, loadChangelog: () async => pChangelog),
    ),
  );

  testWidgets('au premier lancement, rien n\'est montré et tout est retenu', (pTester) async {
    final vStore = MemorySeenNewsStore();

    await pTester.pumpWidget(card(vStore, vNew));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('whats-new')), findsNothing);
    expect(vStore.saved, allFingerprints(latestReleaseNotes(vNew)));
  });

  testWidgets('sans nouveauté, la carte n\'apparaît pas', (pTester) async {
    final vStore = MemorySeenNewsStore(allFingerprints(latestReleaseNotes(vOld)));

    await pTester.pumpWidget(card(vStore, vOld));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('whats-new')), findsNothing);
  });

  testWidgets('les nouveautés sont comptées, abrégées, et « Compris » les range', (pTester) async {
    final vStore = MemorySeenNewsStore(allFingerprints(latestReleaseNotes(vOld)));

    await pTester.pumpWidget(card(vStore, vNew));
    await pTester.pumpAndSettle();

    expect(find.text('6 nouveautés depuis ta dernière visite'), findsOneWidget);
    expect(find.text('Ajouté : Une fonction toute neuve.'), findsOneWidget);
    expect(find.textContaining('Et une sixième'), findsNothing);
    expect(find.text('et 1 autre, dans « À propos »'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('whats-new-done')));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('whats-new')), findsNothing);
    expect(vStore.saved, allFingerprints(latestReleaseNotes(vNew)));
  });

  testWidgets('un CHANGELOG illisible ne casse rien', (pTester) async {
    final vStore = MemorySeenNewsStore({1});

    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: WhatsNewCard(store: vStore, loadChangelog: () async => throw Exception('absent')),
        ),
      ),
    );
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('whats-new')), findsNothing);
  });
}
