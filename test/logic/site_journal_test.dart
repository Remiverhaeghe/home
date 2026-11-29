import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/notes.dart';
import 'package:home/logic/site_journal.dart';

HouseNote _note(int pDay, String pText, {String? pRoom}) =>
    HouseNote(at: DateTime(2026, 11, pDay), text: pText, room: pRoom);

void main() {
  final vNotes = [
    _note(20, 'Chape coulée', pRoom: 'Salon'),
    _note(12, 'Plinthes posées', pRoom: 'Chambre'),
    _note(15, 'Fenêtre changée'),
    _note(12, 'Murs enduits', pRoom: 'Chambre'),
  ];

  test('du plus ancien au plus récent, sans les notes sans pièce', () {
    final vEntries = buildSiteJournal(pNotes: vNotes, pDrying: {});

    expect(
      [for (final vEntry in vEntries) vEntry.text],
      ['Murs enduits', 'Plinthes posées', 'Chape coulée'],
    );
  });

  test('le début du séchage entre au jour du suivi', () {
    final vEntries = buildSiteJournal(
      pNotes: vNotes,
      pDrying: {'Salon': DateTime(2026, 11, 21, 18)},
    );

    expect(vEntries.last.kind, SiteKind.drying);
    expect(vEntries.last.at, DateTime(2026, 11, 21));
  });

  test('une pièce filtre notes et séchage', () {
    final vEntries = buildSiteJournal(
      pNotes: vNotes,
      pDrying: {'Salon': DateTime(2026, 11, 21), 'Chambre': DateTime(2026, 11, 13)},
      pRoom: 'Chambre',
    );

    expect(vEntries.map((pEntry) => pEntry.room).toSet(), {'Chambre'});
    expect(vEntries, hasLength(3));
  });

  test('la version texte donne une ligne par entrée', () {
    final vText = siteJournalText(
      buildSiteJournal(pNotes: vNotes, pDrying: {'Salon': DateTime(2026, 11, 21)}),
      pDryingLabel: 'Suivi du séchage commencé',
    );

    expect(vText.split('\n'), hasLength(4));
    expect(vText.split('\n').last, '2026-11-21 Salon : Suivi du séchage commencé');
  });

  test('sans rien, un texte vide', () {
    expect(siteJournalText([], pDryingLabel: 'x'), '');
  });
}
