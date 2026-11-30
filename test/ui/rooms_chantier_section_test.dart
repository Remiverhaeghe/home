import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/state/site_budget_controller.dart';
import 'package:home/storage/site_budget_store.dart';
import 'package:home/ui/rooms_chantier_section.dart';

import '../support/localized.dart';

void main() {
  const vAtelier =
      '{"format":"chantier-depenses","version":1,"source":"atelier","expenses":['
      '{"id":"a1","date":"2026-11-10","label":"Colle","amount":12.5}]}';

  Future<SiteBudgetController> controller() async {
    final vController = SiteBudgetController(
      MemorySiteBudgetStore(),
      clock: () => DateTime(2026, 11, 29, 21),
    );
    await vController.load();

    return vController;
  }

  Future<void> show(
    WidgetTester pTester,
    SiteBudgetController pBudget, {
    String? pPicked,
    void Function(String, String)? pSaved,
  }) => pTester.pumpWidget(
    localized(
      Scaffold(
        body: SingleChildScrollView(
          child: RoomsChantierSection(
            budget: pBudget,
            saveFile: (pName, pBytes) async {
              pSaved?.call(pName, utf8.decode(pBytes));

              return true;
            },
            pickFile: () async => pPicked,
            clock: () => DateTime(2026, 11, 29, 21),
          ),
        ),
      ),
    ),
  );

  testWidgets('les dépenses d\'Atelier sont reprises une seule fois', (pTester) async {
    final vBudget = await controller();
    await show(pTester, vBudget, pPicked: vAtelier);

    await pTester.tap(find.byKey(const Key('atelier-budget-import')));
    await pTester.pumpAndSettle();
    expect(find.text('1 dépense reprise.'), findsOneWidget);
    expect(vBudget.items.single.id, 'atelier:a1');
    expect(vBudget.items.single.room, 'Atelier');

    await pTester.tap(find.byKey(const Key('atelier-budget-import')));
    await pTester.pumpAndSettle();
    expect(find.text('Aucune nouvelle dépense.'), findsOneWidget);
    expect(vBudget.items.length, 1);
  });

  testWidgets('un fichier qui n\'est pas un échange est refusé, une annulation ne dit rien', (
    pTester,
  ) async {
    final vBudget = await controller();
    await show(pTester, vBudget, pPicked: '{"autre":1}');
    await pTester.tap(find.byKey(const Key('atelier-budget-import')));
    await pTester.pumpAndSettle();
    expect(find.text('Ce fichier n\'est pas un échange de dépenses de chantier.'), findsOneWidget);

    await show(pTester, vBudget);
    ScaffoldMessenger.of(pTester.element(find.byType(RoomsChantierSection))).clearSnackBars();
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('atelier-budget-import')));
    await pTester.pumpAndSettle();
    expect(find.textContaining('n\'est pas un échange'), findsNothing);
    expect(find.textContaining('Aucune nouvelle'), findsNothing);
    expect(find.textContaining('reprise.'), findsNothing);
  });

  testWidgets('l\'export enregistre les dépenses de Home pour Atelier', (pTester) async {
    final vBudget = await controller();
    await vBudget.add(DateTime(2026, 11, 20), 'Salon', 'Parquet', 600);
    String? vName;
    String? vContent;
    await show(
      pTester,
      vBudget,
      pSaved: (pName, pContent) {
        vName = pName;
        vContent = pContent;
      },
    );

    await pTester.tap(find.byKey(const Key('atelier-budget-export')));
    await pTester.pumpAndSettle();

    expect(vName, 'home-chantier.json');
    final vJson = jsonDecode(vContent!) as Map<String, dynamic>;
    expect((vJson['expenses'] as List).single['label'], 'Parquet');
    expect(((vJson['expenses'] as List).single['id'] as String), startsWith('home:'));
  });

  testWidgets('deux dépenses saisies au même instant ont des identifiants distincts', (
    pTester,
  ) async {
    final vBudget = await controller();
    await vBudget.add(DateTime(2026, 11, 20), 'Salon', 'A', 1);
    await vBudget.add(DateTime(2026, 11, 20), 'Salon', 'B', 2);

    expect(vBudget.items[0].id, isNot(vBudget.items[1].id));
  });
}
