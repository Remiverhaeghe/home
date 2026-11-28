import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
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

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<bool>(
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
    );
  }
}
