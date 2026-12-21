import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../storage/background_files.dart';
import '../storage/quarantine.dart';
import 'action_label.dart';
import 'dashboard_title.dart';
import 'expandable_text.dart';

/// Fichiers mis de côté parce qu'illisibles : dit lesquels, ce qu'il reste à faire, et permet de
/// les effacer. N'apparaît que s'il y en a.
class AboutRecoverySection extends StatefulWidget {
  const AboutRecoverySection({super.key, required this.files});

  final BackgroundFiles files;

  @override
  State<AboutRecoverySection> createState() => _AboutRecoverySectionState();
}

class _AboutRecoverySectionState extends State<AboutRecoverySection> {
  late Future<List<String>> _names = quarantinedNames(widget.files.folder);

  Future<void> _clear() async {
    await clearQuarantine(widget.files.folder);
    setState(() {
      _names = quarantinedNames(widget.files.folder);
    });
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<List<String>>(
      future: _names,
      builder: (pContext, pSnapshot) {
        final vNames = pSnapshot.data ?? const [];
        if (vNames.isEmpty) {
          return const SizedBox.shrink();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 24),
              child: DashboardTitle(icon: Icons.healing, text: vTexts.recoveryTitle),
            ),
            const SizedBox(height: 8),
            ExpandableText(vTexts.recoveryHelp),
            for (final vName in vNames) Text(vName, key: Key('recovery-$vName')),
            TextButton(
              key: const Key('recovery-clear'),
              onPressed: _clear,
              child: ActionLabel(Icons.delete_outline, vTexts.recoveryClear),
            ),
          ],
        );
      },
    );
  }
}
