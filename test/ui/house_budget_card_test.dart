import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/site_budget.dart';
import 'package:home/state/site_budget_controller.dart';
import 'package:home/storage/site_budget_store.dart';
import 'package:home/ui/house_budget_card.dart';

import '../support/localized.dart';

void main() {
  Future<SiteBudgetController> controller(SiteBudgetData pData) async {
    final vController = SiteBudgetController(MemorySiteBudgetStore(pData));
    await vController.load();

    return vController;
  }

  testWidgets('sans dépense ni budget prévu, rien ne s\'affiche', (pTester) async {
    await pTester.pumpWidget(
      localized(HouseBudgetCard(controller: await controller(const SiteBudgetData()))),
    );

    expect(find.byKey(const Key('house-budget')), findsNothing);
  });

  testWidgets('les dépenses seules donnent le total et le nombre de pièces', (pTester) async {
    final vData = SiteBudgetData(
      items: [
        BudgetItem(at: DateTime(2026, 11, 20), room: 'Salon', label: 'Parquet', amount: 600),
        BudgetItem(at: DateTime(2026, 11, 21), room: 'Cuisine', label: 'Colle', amount: 20),
      ],
    );
    await pTester.pumpWidget(localized(HouseBudgetCard(controller: await controller(vData))));

    expect(find.textContaining('620,00 € dépensés, 2 pièces'), findsOneWidget);
  });

  testWidgets('avec un budget prévu, le reste ou le dépassement est donné', (pTester) async {
    final vItems = [
      BudgetItem(at: DateTime(2026, 11, 20), room: 'Salon', label: 'Parquet', amount: 600),
    ];
    await pTester.pumpWidget(
      localized(
        HouseBudgetCard(
          controller: await controller(
            SiteBudgetData(items: vItems, planned: const {'Salon': 1000}),
          ),
        ),
      ),
    );
    expect(find.textContaining('il reste 400,00 €'), findsOneWidget);

    await pTester.pumpWidget(
      localized(
        HouseBudgetCard(
          controller: await controller(
            SiteBudgetData(items: vItems, planned: const {'Salon': 500}),
          ),
        ),
      ),
    );
    await pTester.pump();
    expect(find.textContaining('dépassé de 100,00 €'), findsOneWidget);
  });
}
