import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/notes.dart';
import 'package:home/state/drying_controller.dart';
import 'package:home/state/notes_controller.dart';
import 'package:home/storage/drying_store.dart';
import 'package:home/storage/notes_store.dart';
import 'package:home/ui/site_journal_screen.dart';

import '../support/localized.dart';

void main() {
  Future<void> show(
    WidgetTester pTester, {
    List<HouseNote> pNotes = const [],
    Map<String, DateTime>? pDrying,
    Future<bool> Function(String, Uint8List)? pSave,
  }) async {
    final vNotes = NotesController(MemoryNotesStore([...pNotes]));
    await vNotes.load();
    final vDrying = DryingController(MemoryDryingStore(pDrying));
    await vDrying.load();
    await pTester.pumpWidget(
      localized(
        SiteJournalScreen(
          notes: vNotes,
          drying: vDrying,
          saveFile: pSave,
          clock: () => DateTime(2026, 11, 29, 12),
        ),
      ),
    );
  }

  final vNotes = [
    HouseNote(at: DateTime(2026, 11, 20), text: 'Chape coulée', room: 'Salon'),
    HouseNote(at: DateTime(2026, 11, 12), text: 'Plinthes posées', room: 'Chambre'),
    HouseNote(at: DateTime(2026, 11, 15), text: 'Fenêtre changée'),
  ];

  testWidgets('sans note de pièce, le journal est vide', (pTester) async {
    await show(pTester, pNotes: [vNotes[2]]);

    expect(find.byKey(const Key('journal-none')), findsOneWidget);
  });

  testWidgets('du plus ancien au plus récent, avec le début du séchage', (pTester) async {
    await show(pTester, pNotes: vNotes, pDrying: {'Salon': DateTime(2026, 11, 21)});

    final vOld = pTester.getTopLeft(find.text('Plinthes posées')).dy;
    final vMiddle = pTester.getTopLeft(find.text('Chape coulée')).dy;
    final vLast = pTester.getTopLeft(find.text('Suivi du séchage commencé')).dy;
    expect(vOld, lessThan(vMiddle));
    expect(vMiddle, lessThan(vLast));
    expect(find.text('Fenêtre changée'), findsNothing);
  });

  testWidgets('choisir une pièce filtre le journal', (pTester) async {
    await show(pTester, pNotes: vNotes);

    await pTester.tap(find.byKey(const Key('journal-room-Chambre')));
    await pTester.pump();

    expect(find.text('Plinthes posées'), findsOneWidget);
    expect(find.text('Chape coulée'), findsNothing);
  });

  testWidgets('le texte du journal se copie', (pTester) async {
    String? vCopied;
    pTester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (
      pCall,
    ) async {
      if (pCall.method == 'Clipboard.setData') {
        vCopied = (pCall.arguments as Map)['text'] as String;
      }

      return null;
    });
    addTearDown(
      () => pTester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await show(pTester, pNotes: vNotes);

    await pTester.tap(find.byKey(const Key('journal-copy')));
    await pTester.pump();

    expect(vCopied, contains('2026-11-12 Chambre : Plinthes posées'));
    expect(find.text('Journal copié.'), findsOneWidget);
  });

  testWidgets('le journal s\'exporte en PDF seulement avec un moyen d\'enregistrer', (
    pTester,
  ) async {
    await show(pTester, pNotes: vNotes);
    expect(find.byKey(const Key('journal-pdf')), findsNothing);

    String? vName;
    Uint8List? vBytes;
    await show(
      pTester,
      pNotes: vNotes,
      pSave: (pName, pBytes) async {
        vName = pName;
        vBytes = pBytes;

        return true;
      },
    );
    await pTester.tap(find.byKey(const Key('journal-pdf')));
    await pTester.pump();

    expect(vName, 'home-journal-chantier.pdf');
    expect(latin1.decode(vBytes!), contains('Plinthes pos'));
    expect(find.text('Journal enregistré.'), findsOneWidget);
  });
}
