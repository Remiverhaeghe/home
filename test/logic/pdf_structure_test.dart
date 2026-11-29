import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/monthly_report.dart';
import 'package:home/logic/notes.dart';
import 'package:home/logic/pdf_report.dart';
import 'package:home/logic/room_sheet.dart';
import 'package:home/logic/site_journal.dart';

/// Tous les PDF de l'appli passent par le même assemblage : ce test vérifie, pour chacun, que le
/// fichier est bien formé (références, longueurs, nombre de pages) même avec beaucoup de texte.
void main() {
  final vNow = DateTime(2026, 11, 29, 12);
  final vNotes = [
    for (var vIndex = 0; vIndex < 90; vIndex++)
      HouseNote(
        at: DateTime(2026, 11, 1 + vIndex % 28),
        text: 'Note ${List.filled(12, 'travaux').join(' ')} $vIndex',
        room: 'Salon',
      ),
  ];

  final vBuilders = <String, Uint8List Function()>{
    'rapport du mois': () => buildMonthlyReportPdf(
      MonthlyReport(month: DateTime(2026, 11), rooms: const [], notes: vNotes),
      vNow,
    ),
    'journal de chantier': () => buildSiteJournalPdf(
      buildSiteJournal(pNotes: vNotes, pDrying: {'Salon': DateTime(2026, 11, 3)}),
      vNow,
      pDryingLabel: 'Suivi du séchage commencé',
    ),
    'fiche de pièce': () => buildRoomSheetPdf(
      RoomSheet(
        room: 'Salon',
        sensors: const ['a'],
        notes: vNotes,
        days: 7,
        readingCount: 40,
        area: 25,
        ceiling: 2.5,
        temp: 20,
        humidity: 50,
        tempMin: 18,
        tempMax: 22,
        tempMean: 20,
      ),
      vNow,
    ),
  };

  for (final vEntry in vBuilders.entries) {
    group(vEntry.key, () {
      late String vText;
      setUp(() => vText = latin1.decode(vEntry.value()));

      test('il commence et finit comme un PDF', () {
        expect(vText, startsWith('%PDF-1.4'));
        expect(vText.trimRight(), endsWith('%%EOF'));
      });

      test('les positions du tableau de références pointent sur les objets', () {
        final vStart = int.parse(RegExp(r'startxref\n(\d+)').firstMatch(vText)!.group(1)!);
        expect(vText.substring(vStart), startsWith('xref'));
        final vOffsets = RegExp(
          r'(\d{10}) 00000 n',
        ).allMatches(vText).map((pMatch) => int.parse(pMatch[1]!));
        for (final (vIndex, vOffset) in vOffsets.indexed) {
          expect(vText.substring(vOffset), startsWith('${vIndex + 1} 0 obj'));
        }
      });

      test('la longueur déclarée de chaque contenu est la longueur réelle', () {
        final vMatches = RegExp(r'/Length (\d+) >>\nstream\n').allMatches(vText);
        expect(vMatches, isNotEmpty);
        for (final vMatch in vMatches) {
          final vLength = int.parse(vMatch.group(1)!);
          expect(vText.substring(vMatch.end + vLength), startsWith('endstream'));
        }
      });

      test('le nombre de pages déclaré est celui des pages écrites', () {
        final vCount = int.parse(RegExp(r'/Count (\d+)').firstMatch(vText)!.group(1)!);
        expect(RegExp(r'/Type /Page ').allMatches(vText), hasLength(vCount));
      });
    });
  }
}
