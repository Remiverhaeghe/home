import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/state/site_budget_controller.dart';
import 'package:home/storage/course_list_store.dart';
import 'package:home/storage/site_budget_store.dart';
import 'package:home/ui/room_courses_section.dart';

import '../support/localized.dart';

void main() {
  const vFile =
      '{"format":"chantier-depenses","version":1,"source":"atelier","expenses":[],'
      '"shopping":[{"room":"Salon","lines":['
      '{"id":"atelier:Salon:parquetPacks","label":"Paquets de parquet","quantity":7,"unitPrice":30.5},'
      '{"id":"atelier:Salon:rollers","label":"Rouleaux","quantity":2}]}]}';

  Future<(SiteBudgetController, MemoryCourseListStore)> build() async {
    final vStore = MemoryCourseListStore();
    final vController = SiteBudgetController(MemorySiteBudgetStore(), courseStore: vStore);
    await vController.load();

    return (vController, vStore);
  }

  Future<void> show(WidgetTester pTester, SiteBudgetController pController, String pRoom) =>
      pTester.pumpWidget(
        localized(
          Scaffold(
            body: RoomCoursesSection(room: pRoom, controller: pController),
          ),
        ),
      );

  testWidgets('rien ne s\'affiche sans courses pour la pièce', (pTester) async {
    final (vController, _) = await build();
    await vController.importExchange(vFile);

    await show(pTester, vController, 'Cuisine');

    expect(find.byType(CheckboxListTile), findsNothing);
  });

  testWidgets('les courses d\'Atelier se cochent et le reste se met à jour', (pTester) async {
    final (vController, vStore) = await build();
    await vController.importExchange(vFile);
    await show(pTester, vController, 'Salon');

    expect(find.text('7 × Paquets de parquet'), findsOneWidget);
    expect(find.text('213,50 €'), findsOneWidget);
    expect(find.text('Reste à acheter : 213,50 € (des prix manquent)'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('course-atelier:Salon:rollers')));
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('course-atelier:Salon:parquetPacks')));
    await pTester.pump();

    expect(vStore.saved.where((pLine) => pLine.done).length, 2);
    expect(find.byKey(const Key('courses-rest')), findsNothing);
  });

  testWidgets('reprendre le même fichier ne double pas les lignes et garde le coché', (
    pTester,
  ) async {
    final (vController, _) = await build();
    await vController.importExchange(vFile);
    await vController.setCourseDone('atelier:Salon:rollers', true);
    await vController.importExchange(vFile);

    expect(vController.courses.length, 2);
    expect(vController.courses.last.done, isTrue);
  });

  testWidgets('un fichier sans courses laisse la liste telle quelle', (pTester) async {
    final (vController, _) = await build();
    await vController.importExchange(vFile);
    await vController.importExchange(
      '{"format":"chantier-depenses","version":1,"source":"atelier","expenses":[]}',
    );

    expect(vController.courses.length, 2);
  });

  testWidgets('sans fichier de courses, rien n\'est gardé', (pTester) async {
    final vController = SiteBudgetController(MemorySiteBudgetStore());
    await vController.load();
    await vController.importExchange(vFile);
    await vController.setCourseDone('x', true);

    expect(vController.courses, isEmpty);
  });
}
