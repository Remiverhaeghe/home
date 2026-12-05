import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/backup_health.dart';
import 'theme.dart';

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

    final vGood = HomeColors.of(pContext).good;

    Widget line(IconData pIcon, Color pColor, String pText, Key pKey, {bool pWarn = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(pIcon, size: 16, color: pColor),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  pText,
                  key: pKey,
                  style: pWarn ? TextStyle(color: vWarn) : null,
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (last == null)
          line(
            Icons.cloud_off,
            vWarn,
            vTexts.backupHealthNever,
            const Key('backup-health-never'),
            pWarn: true,
          )
        else ...[
          line(
            Icons.cloud_done_outlined,
            vGood,
            vTexts.backupHealthLast(vDate.format(last!)),
            const Key('backup-health-last'),
          ),
          if (backupStale(last, now))
            line(
              Icons.schedule,
              vWarn,
              vTexts.backupHealthStale(vAge!),
              const Key('backup-health-stale'),
              pWarn: true,
            ),
        ],
        const SizedBox(height: 4),
        if (unreadable.isEmpty)
          line(
            Icons.check_circle_outline,
            vGood,
            vTexts.backupHealthFilesOk,
            const Key('backup-health-ok'),
          )
        else
          line(
            Icons.error_outline,
            vWarn,
            vTexts.backupHealthUnreadable(unreadable.join(', ')),
            const Key('backup-health-unreadable'),
            pWarn: true,
          ),
      ],
    );
  }
}
