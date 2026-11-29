import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/backup_health.dart';

/// État des sauvegardes : date de la dernière, avertissement au-delà de 30 jours, fichiers de
/// données que l'appli ne sait plus lire.
class BackupHealthSection extends StatelessWidget {
  const BackupHealthSection({
    super.key,
    required this.last,
    required this.now,
    required this.unreadable,
  });

  final DateTime? last;
  final DateTime now;
  final List<String> unreadable;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vDate = DateFormat.yMMMd(Localizations.localeOf(pContext).toString());
    final vAge = backupAgeDays(last, now);
    final vWarn = Theme.of(pContext).colorScheme.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (last == null)
          Text(
            vTexts.backupHealthNever,
            key: const Key('backup-health-never'),
            style: TextStyle(color: vWarn),
          )
        else ...[
          Text(vTexts.backupHealthLast(vDate.format(last!)), key: const Key('backup-health-last')),
          if (backupStale(last, now))
            Text(
              vTexts.backupHealthStale(vAge!),
              key: const Key('backup-health-stale'),
              style: TextStyle(color: vWarn),
            ),
        ],
        const SizedBox(height: 4),
        if (unreadable.isEmpty)
          Text(vTexts.backupHealthFilesOk, key: const Key('backup-health-ok'))
        else
          Text(
            vTexts.backupHealthUnreadable(unreadable.join(', ')),
            key: const Key('backup-health-unreadable'),
            style: TextStyle(color: vWarn),
          ),
      ],
    );
  }
}
