/// Journal de chantier : les notes de pièce et les débuts de suivi du séchage, rangés par date, du
/// plus ancien au plus récent, avec une version texte à envoyer ou à garder.
library;

import 'notes.dart';

enum SiteKind { note, drying }

class SiteEntry {
  const SiteEntry({required this.at, required this.text, required this.kind, this.room});

  final DateTime at;
  final String text;
  final SiteKind kind;
  final String? room;
}

/// Entrées du journal. Seules les notes rattachées à une pièce comptent comme chantier ; avec
/// [pRoom], seule cette pièce est gardée. À date égale, l'ordre de saisie est conservé.
List<SiteEntry> buildSiteJournal({
  required List<HouseNote> pNotes,
  required Map<String, DateTime> pDrying,
  String? pRoom,
}) {
  final vEntries = <SiteEntry>[
    for (final vNote in pNotes.reversed)
      if (vNote.room != null && (pRoom == null || vNote.room == pRoom))
        SiteEntry(at: vNote.at, text: vNote.text, kind: SiteKind.note, room: vNote.room),
    for (final vEntry in pDrying.entries)
      if (pRoom == null || vEntry.key == pRoom)
        SiteEntry(
          at: DateTime(vEntry.value.year, vEntry.value.month, vEntry.value.day),
          text: '',
          kind: SiteKind.drying,
          room: vEntry.key,
        ),
  ];
  // Tri stable : Dart garantit l'ordre d'origine pour les dates égales avec ce comparateur
  final rSorted =
      [for (var vIndex = 0; vIndex < vEntries.length; vIndex++) (vIndex, vEntries[vIndex])]
        ..sort((pA, pB) {
          final vCompare = pA.$2.at.compareTo(pB.$2.at);

          return vCompare != 0 ? vCompare : pA.$1.compareTo(pB.$1);
        });

  return [for (final vPair in rSorted) vPair.$2];
}

String _date(DateTime pAt) =>
    '${pAt.year}-${pAt.month.toString().padLeft(2, '0')}-${pAt.day.toString().padLeft(2, '0')}';

/// Version texte : une ligne par entrée, `date pièce : texte`. [pDryingLabel] est le libellé d'un
/// début de suivi du séchage, donné par l'écran pour rester traduit.
String siteJournalText(List<SiteEntry> pEntries, {required String pDryingLabel}) => pEntries
    .map(
      (pEntry) =>
          '${_date(pEntry.at)} ${pEntry.room ?? ''} : '
          '${pEntry.kind == SiteKind.drying ? pDryingLabel : pEntry.text}',
    )
    .join('\n');
