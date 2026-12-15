import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/data_tools.dart';
import '../storage/backup_files.dart';
import 'dashboard_title.dart';

/// Place prise par les données de Home : le total, puis chaque fichier du plus gros au plus petit.
class DataSizeSection extends StatelessWidget {
  const DataSizeSection({super.key, required this.files, this.refresh = 0});

  final BackupFiles files;

  /// Change quand les données changent (purge, restauration) pour relire les tailles.
  final int refresh;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<Map<String, String>>(
      key: ValueKey(refresh),
      future: files.collect(),
      builder: (pContext, pSnapshot) {
        final vSizes = dataSizes(pSnapshot.data ?? const {});
        if (vSizes.isEmpty) {
          return const SizedBox.shrink();
        }
        final vTotal = vSizes.fold<int>(0, (pSum, pSize) => pSum + pSize.bytes);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.storage, text: vTexts.dataSizeTitle),
            const SizedBox(height: 4),
            Text(vTexts.dataSizeTotal(formatBytes(vTotal)), key: const Key('data-size-total')),
            if (dataSizeAlert(vTotal))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  vTexts.dataSizeAlert(formatBytes(dataSizeAlertBytes)),
                  key: const Key('data-size-alert'),
                  style: TextStyle(color: Theme.of(pContext).colorScheme.error),
                ),
              ),
            for (final vSize in vSizes.take(5))
              Text(
                '${vSize.name} : ${formatBytes(vSize.bytes)}',
                key: Key('data-size-${vSize.name}'),
              ),
          ],
        );
      },
    );
  }
}
