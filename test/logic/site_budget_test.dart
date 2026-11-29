import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/monthly_report.dart';
import 'package:home/logic/pdf_report.dart';
import 'package:home/logic/room_sheet.dart';
import 'package:home/logic/site_budget.dart';
import 'package:home/state/site_budget_controller.dart';
import 'package:home/storage/site_budget_store.dart';

void main() {
  final vDay = DateTime(2026, 11, 20);
  final vItems = [
    BudgetItem(
      at: DateTime(2026, 11, 22),
      room: 'Salon',
      label: 'Plinthes',
      amount: 80.5,
      kind: ExpenseKind.materials,
    ),
    BudgetItem(at: vDay, room: 'Salon', label: 'Parquet', amount: 600),
    BudgetItem(at: vDay, room: 'Chambre', label: 'Peinture', amount: 120),
  ];

  test('les dépenses d\'une pièce sont triées par date et totalisées', () {
    expect(
      [for (final vItem in itemsOfRoom(vItems, 'Salon')) vItem.label],
      ['Parquet', 'Plinthes'],
    );
    expect(roomTotal(vItems, 'Salon'), 680.5);
    expect(roomTotal(vItems, 'Cuisine'), 0);
    expect(totalsByRoom(vItems), {'Salon': 680.5, 'Chambre': 120});
  });

  test('le fichier se relit tel qu\'il a été écrit', () {
    final vBack = parseSiteBudget(
      siteBudgetJson(SiteBudgetData(items: vItems, planned: const {'Salon': 900})),
    );
    expect(vBack.items.length, 3);
    expect(vBack.items.map((pItem) => pItem.id), vItems.map((pItem) => pItem.id));
    expect(vBack.items.first.label, 'Plinthes');
    expect(vBack.items.first.amount, 80.5);
    expect(vBack.items.first.at, DateTime(2026, 11, 22));
    expect(vBack.items.first.kind, ExpenseKind.materials);
    expect(vBack.planned, {'Salon': 900});
  });

  test('un fichier abîmé ou une ligne invalide n\'ajoutent rien', () {
    expect(parseSiteBudget('pas du json').items, isEmpty);
    expect(parseSiteBudget('{"version":2,"items":[]}').items, isEmpty);
    expect(parseSiteBudget('{"version":1,"items":3}').items, isEmpty);
    const vBad =
        '{"version":1,"items":[3,'
        '{"at":"2026-11-20","room":"Salon","label":"ok","amount":10},'
        '{"at":"x","room":"Salon","label":"date","amount":10},'
        '{"at":"2026-11-20","room":"","label":"pièce","amount":10},'
        '{"at":"2026-11-20","room":"Salon","label":" ","amount":10},'
        '{"at":"2026-11-20","room":"Salon","label":"nul","amount":0},'
        '{"at":"2026-11-20","room":"Salon","label":"texte","amount":"10"}]}';
    expect([for (final vItem in parseSiteBudget(vBad).items) vItem.label], ['ok']);
  });

  test('le contrôleur refuse un montant nul ou un libellé vide, et garde le reste', () async {
    final vStore = MemorySiteBudgetStore();
    final vController = SiteBudgetController(vStore);
    expect(await vController.add(vDay, 'Salon', ' ', 10), isFalse);
    expect(await vController.add(vDay, 'Salon', 'Colle', 0), isFalse);
    expect(await vController.add(vDay, 'Salon', 'Colle', -5), isFalse);
    expect(await vController.add(vDay, 'Salon', 'Colle', double.infinity), isFalse);
    expect(await vController.add(DateTime(2026, 11, 20, 14, 30), 'Salon', ' Colle ', 12.5), isTrue);
    expect(vStore.saved.items.single.label, 'Colle');
    expect(vStore.saved.items.single.at, vDay);

    final vReloaded = SiteBudgetController(vStore);
    await vReloaded.load();
    expect(vReloaded.items.length, 1);
    await vReloaded.remove(vReloaded.items.single);
    expect(vStore.saved.items, isEmpty);
  });

  test('la fiche PDF reprend les dépenses et leur total', () {
    const vSheet = RoomSheet(room: 'Salon', sensors: ['a'], notes: [], days: 7, readingCount: 0);
    final vWith = String.fromCharCodes(
      buildRoomSheetPdf(vSheet, vDay, pBudget: itemsOfRoom(vItems, 'Salon')),
    );
    expect(vWith, contains('Budget du chantier'));
    expect(vWith, contains('Parquet, 600,00 EUR'));
    expect(vWith, contains('Total : 680,50 EUR'));
    expect(String.fromCharCodes(buildRoomSheetPdf(vSheet, vDay)), isNot(contains('Budget')));
  });

  test('un fichier du premier format se relit, avec la nature « autre »', () {
    final vData = parseSiteBudget(
      '{"version":1,"items":[{"at":"2026-11-20","room":"Salon","label":"Colle","amount":12}]}',
    );
    expect(vData.items.single.kind, ExpenseKind.other);
    expect(vData.planned, isEmpty);
    expect(
      parseSiteBudget(
        '{"version":1,"items":[{"at":"2026-11-20","room":"Salon","label":"x","amount":1,"kind":"zz"}]}',
      ).items.single.kind,
      ExpenseKind.other,
    );
  });

  test('les budgets prévus illisibles ou nuls sont ignorés', () {
    final vData = parseSiteBudget(
      '{"version":1,"items":[],"planned":{"Salon":500,"Cuisine":0,"Bureau":"x","Cave":-3}}',
    );
    expect(vData.planned, {'Salon': 500});
    expect(parseSiteBudget('{"version":1,"items":[],"planned":3}').planned, isEmpty);
  });

  test('le reste du budget prévu devient négatif quand il est dépassé', () {
    final vData = SiteBudgetData(items: vItems, planned: const {'Salon': 700, 'Chambre': 100});
    expect(remaining(vData, 'Salon'), 19.5);
    expect(remaining(vData, 'Chambre'), -20);
    expect(remaining(vData, 'Cuisine'), isNull);
  });

  test('les totaux par nature et par mois', () {
    expect(totalsByKind(vItems), {ExpenseKind.materials: 80.5, ExpenseKind.other: 720});
    expect(itemsOfMonth(vItems, DateTime(2026, 11)).length, 3);
    expect(itemsOfMonth(vItems, DateTime(2026, 10)), isEmpty);
  });

  test(
    'le CSV est trié par date, avec la virgule décimale et sans point-virgule dans le texte',
    () {
      final vCsv = siteBudgetCsv([
        ...vItems,
        BudgetItem(at: vDay, room: 'Cave', label: 'a;b\nc', amount: 1),
      ]).trim().split('\n');
      expect(vCsv.first, 'date;piece;nature;objet;montant');
      expect(vCsv.length, 5);
      expect(vCsv.last, '2026-11-22;Salon;materials;Plinthes;80,50');
      expect(vCsv, contains('2026-11-20;Cave;other;a b c;1,00'));
    },
  );

  test('le contrôleur garde le budget prévu et le retire à zéro', () async {
    final vStore = MemorySiteBudgetStore();
    final vController = SiteBudgetController(vStore);
    expect(await vController.setPlanned('Salon', double.nan), isFalse);
    expect(await vController.setPlanned('Salon', 800), isTrue);
    await vController.add(vDay, 'Salon', 'Colle', 10, pKind: ExpenseKind.materials);
    expect(vStore.saved.planned, {'Salon': 800});
    expect(vStore.saved.items.single.kind, ExpenseKind.materials);
    await vController.setPlanned('Salon', 0);
    expect(vStore.saved.planned, isEmpty);
    expect(vStore.saved.items.length, 1);
  });

  test('la fiche PDF donne le reste du budget prévu', () {
    const vSheet = RoomSheet(room: 'Salon', sensors: ['a'], notes: [], days: 7, readingCount: 0);
    final vItemsOfRoom = itemsOfRoom(vItems, 'Salon');
    expect(
      String.fromCharCodes(buildRoomSheetPdf(vSheet, vDay, pBudget: vItemsOfRoom, pPlanned: 700)),
      contains('Budget prévu : 700,00 EUR, reste 19,50 EUR'),
    );
    expect(
      String.fromCharCodes(buildRoomSheetPdf(vSheet, vDay, pBudget: vItemsOfRoom, pPlanned: 500)),
      contains('dépassé de 180,50 EUR'),
    );
  });

  test('le rapport du mois reprend les dépenses par pièce', () {
    final vReport = buildMonthlyReport(const [], const House(), DateTime(2026, 11), const []);
    final vText = String.fromCharCodes(buildMonthlyReportPdf(vReport, vDay, pExpenses: vItems));
    expect(vText, contains('Dépenses de chantier'));
    expect(vText, contains('Total : 800,50 EUR'));
    expect(vText, contains('Chambre : 120,00 EUR'));
    expect(
      String.fromCharCodes(buildMonthlyReportPdf(vReport, vDay)),
      isNot(contains('Dépenses de chantier')),
    );
  });

  test('le budget de la maison additionne les dépenses et les budgets prévus', () {
    expect(houseBudget(const SiteBudgetData()), isNull);

    final vSpentOnly = houseBudget(SiteBudgetData(items: vItems))!;
    expect(vSpentOnly.spent, 800.5);
    expect(vSpentOnly.planned, 0);
    expect(vSpentOnly.rooms, 2);
    expect(vSpentOnly.remaining, isNull);

    final vWithPlan = houseBudget(
      SiteBudgetData(items: vItems, planned: const {'Salon': 700, 'Cuisine': 300}),
    )!;
    expect(vWithPlan.planned, 1000);
    expect(vWithPlan.rooms, 3);
    expect(vWithPlan.remaining, 199.5);

    final vOnlyPlan = houseBudget(const SiteBudgetData(planned: {'Salon': 500}))!;
    expect(vOnlyPlan.spent, 0);
    expect(vOnlyPlan.remaining, 500);
  });

  test('le devis joint s\'écrit et se relit, un nom qui sort du dossier est ignoré', () {
    final vItems = [
      BudgetItem(
        at: DateTime(2026, 5, 1),
        room: 'Salon',
        label: 'Parquet',
        amount: 600,
        quote: 'devis-12.pdf',
      ),
    ];

    final vBack = parseSiteBudget(siteBudgetJson(SiteBudgetData(items: vItems)));
    expect(vBack.items.single.quote, 'devis-12.pdf');

    final vText = siteBudgetJson(SiteBudgetData(items: vItems)).replaceFirst(
      'devis-12.pdf',
      '../secret.pdf',
    );
    expect(parseSiteBudget(vText).items.single.quote, isNull);
    expect(isQuoteName('devis-1.png'), isTrue);
    expect(isQuoteName('a/b.pdf'), isFalse);
    expect(isQuoteName('devis.exe'), isFalse);
  });
}

