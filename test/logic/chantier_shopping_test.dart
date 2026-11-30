import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/chantier_shopping.dart';

Map<String, dynamic> _file(List<Map<String, Object?>> pLines, {String pSource = 'atelier'}) => {
  'source': pSource,
  'shopping': [
    {'room': 'Salon', 'lines': pLines},
  ],
};

void main() {
  const vPacks = {'id': 'atelier:Salon:parquetPacks', 'label': 'Paquets', 'quantity': 7};

  test('les lignes du fichier d\'Atelier se lisent avec leur pièce et leur prix', () {
    final vLines = parseExchangeShopping(
      _file([
        {...vPacks, 'unitPrice': 30.5},
        {'id': 'atelier:Salon:rollers', 'label': 'Rouleaux', 'quantity': 2},
      ]),
    )!;

    expect(vLines.map((pLine) => pLine.room), ['Salon', 'Salon']);
    expect(vLines[0].total, 213.5);
    expect(vLines[1].total, isNull);
  });

  test('sans clé shopping ou hors fichier d\'Atelier, la liste n\'est pas touchée', () {
    expect(parseExchangeShopping({'source': 'atelier'}), isNull);
    expect(parseExchangeShopping(_file([vPacks], pSource: 'home')), isNull);
  });

  test('une ligne invalide est ignorée seule', () {
    final vLines = parseExchangeShopping(
      _file([
        vPacks,
        {'id': '', 'label': 'x', 'quantity': 1},
        {'id': 'a', 'label': ' ', 'quantity': 1},
        {'id': 'b', 'label': 'x', 'quantity': 0},
        {'id': 'c', 'label': 'x', 'quantity': 1.5},
        {'id': 'd', 'label': 'x', 'quantity': 1, 'unitPrice': -3},
      ]),
    )!;

    expect(vLines.map((pLine) => pLine.id), ['atelier:Salon:parquetPacks', 'd']);
    expect(vLines.last.unitPrice, isNull);
  });

  test('une pièce sans nom ou sans lignes est ignorée', () {
    final vLines = parseExchangeShopping({
      'source': 'atelier',
      'shopping': [
        'texte',
        {'room': ' ', 'lines': []},
        {'room': 'Salon', 'lines': 3},
        {
          'room': 'Cuisine',
          'lines': [vPacks, 'texte'],
        },
      ],
    })!;

    expect(vLines.single.room, 'Cuisine');
  });

  test('reprendre deux fois ne double rien et garde ce qui est coché', () {
    final vFirst = parseExchangeShopping(_file([vPacks]))!;
    final vChecked = [vFirst.single.withDone(true)];
    final vAgain = mergeCourses(vChecked, parseExchangeShopping(_file([vPacks]))!);

    expect(vAgain.length, 1);
    expect(vAgain.single.done, isTrue);
  });

  test('la quantité reçue remplace l\'ancienne', () {
    final vKnown = parseExchangeShopping(_file([vPacks]))!;
    final vNew = parseExchangeShopping(
      _file([
        {...vPacks, 'quantity': 9},
      ]),
    )!;

    expect(mergeCourses(vKnown, vNew).single.quantity, 9);
  });

  test('une ligne disparue s\'efface sauf si elle est achetée', () {
    final vKnown = [
      const CourseLine(id: 'a', room: 'Salon', label: 'A', quantity: 1),
      const CourseLine(id: 'b', room: 'Salon', label: 'B', quantity: 1, done: true),
      const CourseLine(id: 'c', room: 'Salon', label: 'C', quantity: 1),
    ];
    final vMerged = mergeCourses(vKnown, [
      const CourseLine(id: 'c', room: 'Salon', label: 'C', quantity: 1),
      const CourseLine(id: 'c', room: 'Salon', label: 'C bis', quantity: 4),
    ]);

    expect(vMerged.map((pLine) => pLine.id), ['c', 'b']);
    expect(vMerged.first.label, 'C');
  });

  test('le fichier des courses se relit, abîmé il est vide', () {
    final vLines = [
      const CourseLine(id: 'a', room: 'Salon', label: 'A', quantity: 2, unitPrice: 5, done: true),
      const CourseLine(id: 'b', room: 'Salon', label: 'B', quantity: 1),
    ];
    final vBack = parseCourseList(courseListJson(vLines));

    expect(vBack.map((pLine) => pLine.toJson()), vLines.map((pLine) => pLine.toJson()));
    expect(parseCourseList('pas du json'), isEmpty);
    expect(parseCourseList('{"version":2,"lines":[]}'), isEmpty);
    expect(parseCourseList('{"version":1,"lines":[{"id":"a"},3]}'), isEmpty);
  });

  test('le reste à acheter ignore ce qui est coché et signale un prix manquant', () {
    final vLines = [
      const CourseLine(id: 'a', room: 'Salon', label: 'A', quantity: 2, unitPrice: 5),
      const CourseLine(id: 'b', room: 'Salon', label: 'B', quantity: 1, unitPrice: 9, done: true),
      const CourseLine(id: 'c', room: 'Cuisine', label: 'C', quantity: 1),
    ];

    expect(coursesRemaining(coursesOfRoom(vLines, 'Salon')), (total: 10.0, incomplete: false));
    expect(coursesRemaining(vLines), (total: 10.0, incomplete: true));
  });
}
