import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/backup_status.dart';
import '../logic/house_health.dart' show HealthLevel;
import '../storage/backup_files.dart';
import '../storage/background_files.dart';
import 'level_style.dart';

/// Sauvegardes d'un coup d'œil : la dernière sauvegarde à la main et l'archive automatique, avec
/// leur niveau, pour répondre à « mes données sont-elles à l'abri ? ».
class BackupStatusSection extends StatefulWidget {
  const BackupStatusSection({super.key, required this.files, this.clock = DateTime.now});

  final BackgroundFiles files;
  final DateTime Function() clock;

  @override
  State<BackupStatusSection> createState() => _BackupStatusSectionState();
}

class _BackupStatusSectionState extends State<BackupStatusSection> {
  late final Future<List<StatusItem>> _items = _load();

  Future<List<StatusItem>> _load() async {
    final vNow = widget.clock();
    final vArchive = archiveStatus(
      pEnabled: await widget.files.archiveEnabled(),
      pReport: await widget.files.archiveReport(),
      pNow: vNow,
    );

    return [backupStatus(await BackupFiles(widget.files.folder).lastBackup(), vNow), ?vArchive];
  }

  @override
  Widget build(BuildContext pContext) {
    return FutureBuilder<List<StatusItem>>(
      future: _items,
      builder: (pContext, pSnapshot) {
        final vItems = pSnapshot.data;
        if (vItems == null) {
          return const SizedBox.shrink();
        }
        final vTexts = AppLocalizations.of(pContext);
        final vWhen = DateFormat.yMMMd(Localizations.localeOf(pContext).toString());

        return Card(
          key: const Key('home-status'),
          child: Column(
            children: [
              for (final vItem in vItems)
                ListTile(
                  key: Key('home-status-${vItem.kind.name}'),
                  leading: Icon(
                    levelStyle(pContext, levelOfHealth(vItem.level)).icon,
                    color: levelStyle(pContext, levelOfHealth(vItem.level)).color,
                  ),
                  title: Text(switch (vItem.kind) {
                    StatusKind.backup => vTexts.statusBackup,
                    StatusKind.archive => vTexts.statusArchive,
                  }),
                  subtitle: Text(switch ((vItem.kind, vItem.level)) {
                    (StatusKind.backup, _) when vItem.at == null => vTexts.statusBackupNever,
                    (StatusKind.backup, _) => vTexts.statusLast(vWhen.format(vItem.at!)),
                    (StatusKind.archive, _) when vItem.at == null => vTexts.statusArchiveNone,
                    (StatusKind.archive, HealthLevel.bad) => vTexts.archiveVerifiedBad(
                      vItem.problems.join(', '),
                    ),
                    (StatusKind.archive, _) => vTexts.statusLast(vWhen.format(vItem.at!)),
                  }),
                ),
            ],
          ),
        );
      },
    );
  }
}
