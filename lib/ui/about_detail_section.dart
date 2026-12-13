import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/error_log.dart';
import '../logic/journal_filter.dart';
import '../storage/detail_log.dart';
import 'action_label.dart';

/// Minutes gardées par « Enregistrer les dernières minutes ».
const recentJournalMinutes = 30;

/// Journal détaillé : un interrupteur, puis les lignes notées que l'on peut filtrer par sujet ou
/// par mot, enregistrer en entier ou limiter aux dernières minutes, ou vider.
class AboutDetailSection extends StatefulWidget {
  const AboutDetailSection({
    super.key,
    required this.detail,
    required this.saveFile,
    this.clock = DateTime.now,
  });

  final DetailLog detail;
  final Future<bool> Function(String pFileName, Uint8List pBytes) saveFile;
  final DateTime Function() clock;

  @override
  State<AboutDetailSection> createState() => _AboutDetailSectionState();
}

class _AboutDetailSectionState extends State<AboutDetailSection> {
  late Future<(bool, String)> _state = _load();
  final _topics = <String>{};
  var _query = '';

  Future<(bool, String)> _load() async => (await widget.detail.isOn(), await widget.detail.read());

  void _reload() => setState(() {
    _state = _load();
  });

  Future<void> _switch(bool pOn) async {
    await widget.detail.setOn(pOn: pOn);
    _reload();
  }

  Future<void> _clear() async {
    await widget.detail.clear();
    _topics.clear();
    _reload();
  }

  Future<void> _save(String pFileName, String pText) async {
    final vTexts = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vSaved = await widget.saveFile(
      pFileName,
      Uint8List.fromList(utf8.encode(withVersionHeader(pText))),
    );
    if (vSaved) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.aboutSaved)));
    }
  }

  void _toggleTopic(String pTopic, {required bool pOn}) => setState(() {
    if (pOn) {
      _topics.add(pTopic);
    } else {
      _topics.remove(pTopic);
    }
  });

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<(bool, String)>(
      future: _state,
      builder: (pContext, pSnapshot) {
        final vOn = pSnapshot.data?.$1 ?? false;
        final vText = pSnapshot.data?.$2 ?? '';
        final vAll = parseJournal(vText);
        final vShown = filterJournal(vAll, pTopics: _topics, pQuery: _query);
        final vRecent = lastJournalMinutes(vAll, widget.clock(), recentJournalMinutes);
        final vFiltered = _topics.isNotEmpty || _query.trim().isNotEmpty;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(vTexts.aboutDetailTitle),
              subtitle: Text(vTexts.aboutDetailHelp),
              value: vOn,
              onChanged: _switch,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                if (vText.isNotEmpty)
                  FilledButton.icon(
                    onPressed: () => _save('home-journal-detail.txt', vText),
                    icon: const Icon(Icons.ios_share),
                    label: Text(vTexts.aboutSave),
                  ),
                if (vRecent.isNotEmpty)
                  OutlinedButton.icon(
                    key: const Key('journal-save-recent'),
                    onPressed: () =>
                        _save('home-journal-${recentJournalMinutes}min.txt', journalText(vRecent)),
                    icon: const Icon(Icons.schedule),
                    label: Text(vTexts.journalSaveRecent(recentJournalMinutes)),
                  ),
                if (vText.isNotEmpty)
                  OutlinedButton(
                    onPressed: _clear,
                    child: ActionLabel(Icons.delete_outline, vTexts.aboutClear),
                  ),
                OutlinedButton(
                  onPressed: _reload,
                  child: ActionLabel(Icons.refresh, vTexts.aboutDetailReload),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (vText.isNotEmpty)
              ExpansionTile(
                key: const Key('journal-body'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                leading: const Icon(Icons.article_outlined),
                title: Text(vTexts.journalShow(vAll.isEmpty ? 1 : vAll.length)),
                children: [
                  if (vAll.isNotEmpty) ...[
                    TextField(
                      key: const Key('journal-search'),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        labelText: vTexts.journalSearch,
                      ),
                      onChanged: (pValue) => setState(() => _query = pValue),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final vTopic in journalTopics(vAll))
                          FilterChip(
                            key: Key('journal-topic-$vTopic'),
                            label: Text(vTopic),
                            selected: _topics.contains(vTopic),
                            onSelected: (pOn) => _toggleTopic(vTopic, pOn: pOn),
                          ),
                      ],
                    ),
                    if (vFiltered)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(vTexts.journalCount(vShown.length, vAll.length)),
                      ),
                    const SizedBox(height: 8),
                  ],
                  if (vText.isEmpty)
                    Text(vTexts.aboutDetailEmpty)
                  else if (vAll.isEmpty)
                    SelectableText(
                      vText,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    )
                  else if (vShown.isEmpty)
                    Text(vTexts.journalNothing)
                  else
                    SelectableText(
                      journalText(vShown),
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                ],
              )
            else
              Text(vTexts.aboutDetailEmpty),
          ],
        );
      },
    );
  }
}
