import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/pdf_report.dart';
import 'package:home/logic/room_sheet.dart';
import 'package:home/logic/site_budget.dart';
import 'package:home/state/site_budget_controller.dart';
import 'package:home/storage/site_budget_store.dart';

void main() {
  final vDay = DateTime(2026, 11, 20);
  final vItems = [
    BudgetItem(at: DateTime(2026, 11, 22), room: 'Salon', label: 'Plinthes', amount: 80.5),
    BudgetItem(at: vDay, room: 'Salon', label: 'Parquet', amount: 600),
    BudgetItem(at: vDay, room: 'Chambre', label: 'Peinture', amount: 120),
  ];

  test('les dépenses d\'une pièce sont triées par date et totalisées', () {
    expect([for (final vItem in itemsOfRoom(vItems, 'Salon')) vItem.label], ['Parquet', 'Plinthes']);
    expect(roomTotal(vItems, 'Salon'), 680.5);
    expect(roomTotal(vItems, 'Cuisine'), 0);
    expect(totalsByRoom(vItems), {'Salon': 680.5, 'Chambre': 120});
  });

  test('le fichier se relit tel qu\'il a été écrit', () {
    final vBack = parseSiteBudget(siteBudgetJson(vItems));
    expect(vBack.length, 3);
    expect(vBack.first.label, 'Plinthes');
    expect(vBack.first.amount, 80.5);
    expect(vBack.first.at, DateTime(2026, 11, 22));
  });

  test('un fichier abîmé ou une ligne invalide n\'ajoutent rien', () {
    expect(parseSiteBudget('pas du json'), isEmpty);
    expect(parseSiteBudget('{"version":2,"items":[]}'), isEmpty);
    expect(parseSiteBudget('{"version":1,"items":3}'), isEmpty);
    const vBad =
        '{"version":1,"items":[3,'
        '{"at":"2026-11-20","room":"Salon","label":"ok","amount":10},'
        '{"at":"x","room":"Salon","label":"date","amount":10},'
        '{"at":"2026-11-20","room":"","label":"pièce","amount":10},'
        '{"at":"2026-11-20","room":"Salon","label":" ","amount":10},'
        '{"at":"2026-11-20","room":"Salon","label":"nul","amount":0},'
        '{"at":"2026-11-20","room":"Salon","label":"texte","amount":"10"}]}';
    expect([for (final vItem in parseSiteBudget(vBad)) vItem.label], ['ok']);
  });

  test('le contrôleur refuse un montant nul ou un libellé vide, et garde le reste', () async {
    final vStore = MemorySiteBudgetStore();
    final vController = SiteBudgetController(vStore);
    expect(await vController.add(vDay, 'Salon', ' ', 10), isFalse);
    expect(await vController.add(vDay, 'Salon', 'Colle', 0), isFalse);
    expect(await vController.add(vDay, 'Salon', 'Colle', -5), isFalse);
    expect(await vController.add(vDay, 'Salon', 'Colle', double.infinity), isFalse);
    expect(await vController.add(DateTime(2026, 11, 20, 14, 30), 'Salon', ' Colle ', 12.5), isTrue);
    expect(vStore.saved.single.label, 'Colle');
    expect(vStore.saved.single.at, vDay);

    final vReloaded = SiteBudgetController(vStore);
    await vReloaded.load();
    expect(vReloaded.items.length, 1);
    await vReloaded.remove(vReloaded.items.single);
    expect(vStore.saved, isEmpty);
  });

  test('la fiche PDF reprend les dépenses et leur total', () {
    const vSheet = RoomSheet(
      room: 'Salon',
      sensors: ['a'],
      notes: [],
      days: 7,
      readingCount: 0,
    );
    final vWith = String.fromCharCodes(
      buildRoomSheetPdf(vSheet, vDay, pBudget: itemsOfRoom(vItems, 'Salon')),
    );
    expect(vWith, contains('Budget du chantier'));
    expect(vWith, contains('Parquet, 600,00 EUR'));
    expect(vWith, contains('Total : 680,50 EUR'));
    expect(String.fromCharCodes(buildRoomSheetPdf(vSheet, vDay)), isNot(contains('Budget')));
  });
}
