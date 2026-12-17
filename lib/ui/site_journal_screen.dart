import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/pdf_report.dart';
import '../logic/site_journal.dart';
import '../state/drying_controller.dart';
import '../state/notes_controller.dart';
import 'units_scope.dart';

/// Journal de chantier : notes de pièce et débuts de séchage, du plus ancien au plus récent, par
/// pièce au choix, avec le texte à copier.
class SiteJournalScreen extends StatefulWidget {
  const SiteJournalScreen({
    super.key,
    required this.notes,
    this.drying,
    this.saveFile,
    this.clock = DateTime.now,
  });

  final NotesController notes;
  final DryingController? drying;

  /// Enregistre un fichier ; sans lui, pas d'export PDF.
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;
  final DateTime Function() clock;

  @override
  State<SiteJournalScreen> createState() => _SiteJournalScreenState();
}

class _SiteJournalScreenState extends State<SiteJournalScreen> {
  String? _room;

  List<SiteEntry> _entries(String? pRoom) => buildSiteJournal(
    pNotes: widget.notes.notes,
    pDrying: widget.drying?.watched ?? const {},
    pRoom: pRoom,
  );

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vDate = DateFormat.yMMMd(Localizations.localeOf(pContext).toString());

    return ListenableBuilder(
      listenable: Listenable.merge([widget.notes, ?widget.drying]),
      builder: (pContext, _) {
        final vAll = _entries(null);
        final vRooms = {for (final vEntry in vAll) vEntry.room!}.toList()..sort();
        final vRoom = vRooms.contains(_room) ? _room : null;
        final vShown = vRoom == null ? vAll : _entries(vRoom);

        return Scaffold(
          appBar: AppBar(
            title: Text(vTexts.siteJournalTitle),
            actions: [
              if (widget.saveFile != null)
                IconButton(
                  key: const Key('journal-pdf'),
                  tooltip: vTexts.siteJournalPdf,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  onPressed: vShown.isEmpty
                      ? null
                      : () async {
                          final vMessenger = ScaffoldMessenger.of(pContext);
                          final vPdf = buildSiteJournalPdf(
                            vShown,
                            widget.clock(),
                            pDryingLabel: vTexts.siteJournalDrying,
                            pUnits: UnitsScope.of(pContext),
                          );
                          if (await widget.saveFile!('home-journal-chantier.pdf', vPdf)) {
                            vMessenger.showSnackBar(
                              SnackBar(content: Text(vTexts.siteJournalPdfSaved)),
                            );
                          }
                        },
                ),
              IconButton(
                key: const Key('journal-copy'),
                tooltip: vTexts.siteJournalCopy,
                icon: const Icon(Icons.copy_outlined),
                onPressed: vShown.isEmpty
                    ? null
                    : () async {
                        final vMessenger = ScaffoldMessenger.of(pContext);
                        await Clipboard.setData(
                          ClipboardData(
                            text: siteJournalText(vShown, pDryingLabel: vTexts.siteJournalDrying),
                          ),
                        );
                        vMessenger.showSnackBar(SnackBar(content: Text(vTexts.siteJournalCopied)));
                      },
              ),
            ],
          ),
          body: vAll.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(vTexts.siteJournalNone, key: const Key('journal-none')),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(vTexts.siteJournalAllRooms),
                          selected: vRoom == null,
                          onSelected: (_) => setState(() => _room = null),
                        ),
                        for (final vName in vRooms)
                          ChoiceChip(
                            key: Key('journal-room-$vName'),
                            label: Text(vName),
                            selected: vRoom == vName,
                            onSelected: (_) => setState(() => _room = vName),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final vEntry in vShown)
                      ListTile(
                        leading: Icon(
                          vEntry.kind == SiteKind.drying
                              ? Icons.water_drop_outlined
                              : Icons.edit_note_outlined,
                        ),
                        title: Text(
                          vEntry.kind == SiteKind.drying ? vTexts.siteJournalDrying : vEntry.text,
                        ),
                        subtitle: Text('${vDate.format(vEntry.at)} · ${vEntry.room}'),
                      ),
                  ],
                ),
        );
      },
    );
  }
}
