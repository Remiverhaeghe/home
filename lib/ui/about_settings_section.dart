import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/journal_filter.dart';
import '../logic/settings_kind.dart';
import '../storage/settings_journal.dart';
import 'action_label.dart';
import 'analysis_blocks.dart';
import 'theme.dart';
import 'expandable_text.dart';

/// Nombre de lignes montrées ; le fichier en garde davantage.
const shownSettingsLines = 20;

/// Journal des réglages changés : quoi et quand, du plus récent au plus ancien, sans les valeurs.
class AboutSettingsSection extends StatefulWidget {
  const AboutSettingsSection({super.key, required this.journal});

  final SettingsJournal journal;

  @override
  State<AboutSettingsSection> createState() => _AboutSettingsSectionState();
}

class _AboutSettingsSectionState extends State<AboutSettingsSection> {
  late Future<List<JournalEntry>> _entries = widget.journal.entries();

  Future<void> _clear() async {
    await widget.journal.clear();
    setState(() {
      _entries = widget.journal.entries();
    });
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vFormat = DateFormat.yMd(Localizations.localeOf(pContext).toString()).add_Hm();

    return AnalysisCard(
      icon: Icons.history,
      color: HomeColors.of(pContext).temperature,
      title: vTexts.aboutSettingsTitle,
      children: [
        const SizedBox(height: 8),
        ExpandableText(vTexts.aboutSettingsHelp),
        const SizedBox(height: 8),
        FutureBuilder<List<JournalEntry>>(
          future: _entries,
          builder: (pContext, pSnapshot) {
            final vEntries = pSnapshot.data;
            if (vEntries == null) {
              return const SizedBox.shrink();
            }
            if (vEntries.isEmpty) {
              return Text(vTexts.aboutSettingsEmpty, key: const Key('settings-journal-empty'));
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (vIndex, vEntry) in vEntries.take(shownSettingsLines).indexed)
                  Text(
                    '${vFormat.format(vEntry.at)} · '
                    '${vTexts.settingKindLine(settingKindNamed(vEntry.message)?.name ?? 'other')}',
                    key: Key('settings-journal-line-$vIndex'),
                  ),
                TextButton(
                  key: const Key('settings-journal-clear'),
                  onPressed: _clear,
                  child: ActionLabel(Icons.delete_outline, vTexts.aboutSettingsClear),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
