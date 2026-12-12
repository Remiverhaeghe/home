import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/home_status.dart';
import '../logic/house_health.dart' show HealthLevel;
import '../storage/backup_files.dart';
import '../storage/background_files.dart';
import 'theme.dart';

/// Sauvegardes d'un coup d'œil : la dernière sauvegarde à la main et l'archive automatique, avec
/// leur niveau, pour répondre à « mes données sont-elles à l'abri ? ».
class HomeStatusSection extends StatefulWidget {
  const HomeStatusSection({super.key, required this.files, this.clock = DateTime.now});

  final BackgroundFiles files;
  final DateTime Function() clock;

  @override
  State<HomeStatusSection> createState() => _HomeStatusSectionState();
}

class _HomeStatusSectionState extends State<HomeStatusSection> {
  late final Future<List<StatusItem>> _items = _load();

  Future<List<StatusItem>> _load() async {
    final vNow = widget.clock();
    final vArchive = archiveStatus(
      pEnabled: await widget.files.archiveEnabled(),
      pReport: await widget.files.archiveReport(),
      pNow: vNow,
    );

    return [
      backupStatus(await BackupFiles(widget.files.folder).lastBackup(), vNow),
      ?vArchive,
    ];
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
        final vColors = HomeColors.of(pContext);
        final vWhen = DateFormat.yMMMd(Localizations.localeOf(pContext).toString());

        return Card(
          key: const Key('home-status'),
          child: Column(
            children: [
              for (final vItem in vItems)
                ListTile(
                  key: Key('home-status-${vItem.kind.name}'),
                  leading: Icon(
                    switch (vItem.level) {
                      HealthLevel.ok => Icons.check_circle_outline,
                      HealthLevel.warn => Icons.warning_amber_outlined,
                      HealthLevel.bad => Icons.error_outline,
                    },
                    color: switch (vItem.level) {
                      HealthLevel.ok => vColors.good,
                      HealthLevel.warn => vColors.warning,
                      HealthLevel.bad => Theme.of(pContext).colorScheme.error,
                    },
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
