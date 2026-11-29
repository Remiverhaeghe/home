import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/archive_check.dart';
import '../storage/background_files.dart';

/// Interrupteur de l'archive automatique : chaque semaine, le service de relevé range une copie
/// datée de la configuration et des relevés dans le dossier de l'appli (les quatre dernières).
class AutoArchiveSection extends StatefulWidget {
  const AutoArchiveSection({super.key, required this.files});

  final BackgroundFiles files;

  @override
  State<AutoArchiveSection> createState() => _AutoArchiveSectionState();
}

class _AutoArchiveSectionState extends State<AutoArchiveSection> {
  late Future<bool> _on = widget.files.archiveEnabled();
  late final Future<ArchiveReport?> _report = widget.files.archiveReport();

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FutureBuilder<bool>(
          future: _on,
          builder: (pContext, pSnapshot) => SwitchListTile(
            key: const Key('archive-switch'),
            contentPadding: EdgeInsets.zero,
            title: Text(vTexts.archiveTitle),
            subtitle: Text(vTexts.archiveHint),
            value: pSnapshot.data ?? false,
            onChanged: (pOn) async {
              await widget.files.setArchiveEnabled(pOn: pOn);
              if (mounted) {
                setState(() {
                  _on = widget.files.archiveEnabled();
                });
              }
            },
          ),
        ),
        FutureBuilder<ArchiveReport?>(
          future: _report,
          builder: (pContext, pSnapshot) {
            final vReport = pSnapshot.data;
            if (vReport == null) {
              return const SizedBox.shrink();
            }
            final vWhen = DateFormat.yMMMd(Localizations.localeOf(pContext).toString());

            return Text(
              vReport.ok
                  ? vTexts.archiveVerifiedOk(vReport.files, vWhen.format(vReport.at))
                  : vTexts.archiveVerifiedBad(vReport.problems.join(', ')),
              key: const Key('archive-report'),
              style: TextStyle(
                color: vReport.ok ? null : Theme.of(pContext).colorScheme.error,
              ),
            );
          },
        ),
      ],
    );
  }
}
