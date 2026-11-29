import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/chantier_exchange.dart';
import 'package:home/logic/site_budget.dart';

String _atelier(List<Map<String, Object?>> pExpenses) => jsonEncode({
  'format': 'chantier-depenses',
  'version': 1,
  'source': 'atelier',
  'expenses': pExpenses,
});

void main() {
  final vNow = DateTime(2026, 11, 29, 21);
  final vData = SiteBudgetData(
    items: [
      BudgetItem(
        at: DateTime(2026, 11, 20),
        room: 'Salon',
        label: 'Parquet',
        amount: 600,
        kind: ExpenseKind.materials,
        id: 'home:1',
      ),
      BudgetItem(
        at: DateTime(2026, 11, 21),
        room: 'Atelier',
        label: 'Ticket',
        amount: 40,
        id: 'atelier:7',
      ),
    ],
    planned: const {'Salon': 700},
  );

  test('l\'export garde les dépenses de Home et pas celles venues d\'Atelier', () {
    final vJson = jsonDecode(chantierExportJson(vData, vNow)) as Map<String, dynamic>;

    expect(vJson['format'], 'chantier-depenses');
    expect(vJson['source'], 'home');
    expect(vJson['plannedByRoom'], {'Salon': 700});
    final vExpenses = vJson['expenses'] as List;
    expect(vExpenses.length, 1);
    expect(vExpenses.single, {
      'id': 'home:1',
      'date': '2026-11-20',
      'room': 'Salon',
      'label': 'Parquet',
      'amount': 600.0,
      'kind': 'materials',
    });
  });

  test('un fichier de Home se relit tel quel, budget prévu compris', () {
    final vBack = parseChantierExchange(chantierExportJson(vData, vNow))!;

    expect(vBack.items.single.id, 'home:1');
    expect(vBack.items.single.kind, ExpenseKind.materials);
    expect(vBack.planned, {'Salon': 700});
  });

  test('les dépenses d\'Atelier reçoivent le préfixe et la pièce « Atelier »', () {
    final vParsed = parseChantierExchange(
      _atelier([
        {'id': 'a1', 'date': '2026-11-10', 'label': ' Colle ', 'amount': 12.5},
        {'id': 'a2', 'date': '2026-11-11', 'room': 'Cuisine', 'label': 'Peinture', 'amount': 80},
        {'id': 'atelier:a3', 'date': '2026-11-12', 'label': 'Déjà préfixée', 'amount': 5},
      ]),
    )!;

    expect(
      [for (final vItem in vParsed.items) vItem.id],
      ['atelier:a1', 'atelier:a2', 'atelier:a3'],
    );
    expect(vParsed.items.first.room, 'Atelier');
    expect(vParsed.items.first.label, 'Colle');
    expect(vParsed.items[1].room, 'Cuisine');
    expect(vParsed.planned, isEmpty);
  });

  test('un budget prévu envoyé par Atelier est ignoré', () {
    final vText = jsonEncode({
      'format': 'chantier-depenses',
      'version': 1,
      'source': 'atelier',
      'plannedByRoom': {'Salon': 999},
      'expenses': [],
    });

    expect(parseChantierExchange(vText)!.planned, isEmpty);
  });

  test('ce qui n\'est pas un échange de chantier est refusé', () {
    expect(parseChantierExchange('pas du json'), isNull);
    expect(parseChantierExchange('[]'), isNull);
    expect(parseChantierExchange('{"format":"autre","version":1,"expenses":[]}'), isNull);
    expect(
      parseChantierExchange('{"format":"chantier-depenses","version":2,"expenses":[]}'),
      isNull,
    );
    expect(
      parseChantierExchange('{"format":"chantier-depenses","version":1,"expenses":3}'),
      isNull,
    );
  });

  test('les lignes invalides sont ignorées une à une', () {
    final vParsed = parseChantierExchange(
      _atelier([
        {'id': 'ok', 'date': '2026-11-10', 'label': 'ok', 'amount': 1},
        {'date': '2026-11-10', 'label': 'sans id', 'amount': 1},
        {'id': '', 'date': '2026-11-10', 'label': 'id vide', 'amount': 1},
        {'id': 'd', 'date': 'x', 'label': 'date', 'amount': 1},
        {'id': 'l', 'date': '2026-11-10', 'label': ' ', 'amount': 1},
        {'id': 'z', 'date': '2026-11-10', 'label': 'nul', 'amount': 0},
        {'id': 't', 'date': '2026-11-10', 'label': 'texte', 'amount': '5'},
        {'id': 'n', 'date': '2026-11-10', 'label': 'négatif', 'amount': -2},
      ]),
    )!;

    expect([for (final vItem in vParsed.items) vItem.label], ['ok']);
  });

  test('la reprise ne double jamais une dépense et garde l\'existant', () {
    final vImport = parseChantierExchange(
      _atelier([
        {'id': '7', 'date': '2026-11-21', 'label': 'Ticket', 'amount': 40},
        {'id': '8', 'date': '2026-11-22', 'label': 'Vis', 'amount': 6},
      ]),
    )!;

    final vFirst = mergeChantier(vData, vImport);
    expect(vFirst.added, 1);
    expect(vFirst.data.items.length, 3);
    expect(vFirst.data.items.last.id, 'atelier:8');

    final vSecond = mergeChantier(vFirst.data, vImport);
    expect(vSecond.added, 0);
    expect(identical(vSecond.data, vFirst.data), isTrue);
  });

  test('le budget prévu repris ne remplace pas celui d\'une pièce déjà réglée', () {
    final vImport = ChantierImport(items: const [], planned: const {'Salon': 100, 'Cuisine': 300});
    final vMerged = mergeChantier(vData, vImport);

    expect(vMerged.added, 0);
    expect(vMerged.data.planned, {'Salon': 700, 'Cuisine': 300});
  });

  test('un fichier sans identifiant reçoit toujours le même identifiant', () {
    final vJson =
        '{"version":1,"items":[{"at":"2026-11-20","room":"Salon","label":"Colle","amount":12}]}';
    final vA = parseSiteBudget(vJson).items.single.id;
    final vB = parseSiteBudget(vJson).items.single.id;

    expect(vA, startsWith('home:old-'));
    expect(vA, vB);
    expect(
      BudgetItem(at: DateTime(2026, 11, 20), room: 'Salon', label: 'Autre', amount: 12).id,
      isNot(vA),
    );
  });
}
