import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/detail_log.dart';
import 'package:home/storage/detail_log.dart';
import 'package:home/ui/about_detail_section.dart';

import '../support/localized.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);
  late MemoryDetailLog vLog;
  String? vName;
  Uint8List? vBytes;

  setUp(() {
    vName = null;
    vBytes = null;
    vLog = MemoryDetailLog(on: true)
      ..text = [
        detailEntry(DateTime(2026, 11, 29, 11, 0, 5), 'clim', 'requête : réponse en 310 ms'),
        detailEntry(DateTime(2026, 11, 29, 11, 40), 'poele', 'étape 2'),
        detailEntry(DateTime(2026, 11, 29, 11, 50), 'clim', 'commande refusée : code 403'),
        detailEntry(DateTime(2026, 11, 29, 11, 59, 30), 'service', 'tour terminé'),
      ].join('\n');
  });

  Future<void> open(WidgetTester pTester, {DateTime? pClock}) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: SingleChildScrollView(
            child: AboutDetailSection(
              detail: vLog,
              clock: () => pClock ?? vNow,
              saveFile: (pName, pBytes) async {
                vName = pName;
                vBytes = pBytes;

                return true;
              },
            ),
          ),
        ),
      ),
    );
    await pTester.pumpAndSettle();
    final vBody = find.byKey(const Key('journal-body'));
    if (vBody.evaluate().isNotEmpty) {
      await pTester.tap(vBody);
      await pTester.pumpAndSettle();
    }
  }

  String shown(WidgetTester pTester) =>
      pTester.widget<SelectableText>(find.byType(SelectableText)).data!;

  testWidgets('sans filtre, toutes les lignes sont montrées', (pTester) async {
    await open(pTester);

    expect(shown(pTester).split('\n'), hasLength(4));
    expect(find.textContaining('ligne(s) sur'), findsNothing);
  });

  testWidgets('une puce de sujet ne garde que ses lignes, une seconde en ajoute', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('journal-topic-clim')));
    await pTester.pumpAndSettle();
    expect(shown(pTester).split('\n'), hasLength(2));
    expect(shown(pTester), isNot(contains('[poele]')));
    expect(find.text('2 ligne(s) sur 4'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('journal-topic-poele')));
    await pTester.pumpAndSettle();
    expect(shown(pTester).split('\n'), hasLength(3));

    await pTester.tap(find.byKey(const Key('journal-topic-clim')));
    await pTester.tap(find.byKey(const Key('journal-topic-poele')));
    await pTester.pumpAndSettle();
    expect(shown(pTester).split('\n'), hasLength(4));
  });

  testWidgets('la recherche filtre sur le message', (pTester) async {
    await open(pTester);

    await pTester.enterText(find.byKey(const Key('journal-search')), 'REFUSÉE');
    await pTester.pumpAndSettle();

    expect(shown(pTester), contains('code 403'));
    expect(find.text('1 ligne(s) sur 4'), findsOneWidget);
  });

  testWidgets('un filtre sans résultat le dit', (pTester) async {
    await open(pTester);

    await pTester.enterText(find.byKey(const Key('journal-search')), 'introuvable');
    await pTester.pumpAndSettle();

    expect(find.text('Aucune ligne ne correspond à ce filtre.'), findsOneWidget);
    expect(find.byType(SelectableText), findsNothing);
  });

  testWidgets('les dernières minutes s\'enregistrent seules', (pTester) async {
    await open(pTester);

    await pTester.tap(find.byKey(const Key('journal-save-recent')));
    await pTester.pumpAndSettle();

    expect(vName, 'home-journal-30min.txt');
    final vSaved = utf8.decode(vBytes!);
    expect(vSaved, contains('tour terminé'));
    expect(vSaved, contains('commande refusée'));
    expect(vSaved, isNot(contains('réponse en 310 ms')));
    expect(find.text('Journal enregistré.'), findsOneWidget);
  });

  testWidgets('sans ligne récente, le bouton des dernières minutes n\'apparaît pas', (
    pTester,
  ) async {
    await open(pTester, pClock: DateTime(2026, 11, 30));

    expect(find.byKey(const Key('journal-save-recent')), findsNothing);
    expect(find.text('Enregistrer le journal'), findsOneWidget);
  });

  testWidgets('un journal vide ne propose ni recherche ni puces', (pTester) async {
    vLog.text = '';
    await open(pTester);

    expect(find.text('Rien d\'enregistré pour le moment.'), findsOneWidget);
    expect(find.byKey(const Key('journal-search')), findsNothing);
  });

  testWidgets('un texte qui n\'a pas la forme du journal reste affiché tel quel', (pTester) async {
    vLog.text = 'tout autre chose';
    await open(pTester);

    expect(shown(pTester), 'tout autre chose');
    expect(find.byKey(const Key('journal-search')), findsNothing);
  });
}
