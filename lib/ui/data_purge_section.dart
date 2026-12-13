import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../storage/backup_files.dart';
import 'action_label.dart';

/// Nombre de jours de relevés gardés par la purge.
const purgeKeepDays = 365;

/// Retire les relevés de plus d'un an après confirmation, pour alléger le fichier des capteurs.
class DataPurgeSection extends StatelessWidget {
  const DataPurgeSection({
    super.key,
    required this.files,
    required this.onPurged,
    this.clock = DateTime.now,
  });

  final BackupFiles files;

  /// Relit les données une fois le fichier réécrit.
  final Future<void> Function() onPurged;
  final DateTime Function() clock;

  Future<void> _purge(BuildContext pContext) async {
    final vTexts = AppLocalizations.of(pContext);
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vOk = await showDialog<bool>(
      context: pContext,
      builder: (pDialog) => AlertDialog(
        title: Text(vTexts.dataPurgeTitle),
        content: Text(vTexts.dataPurgeConfirm(purgeKeepDays)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(pDialog, false),
            child: ActionLabel(Icons.close, vTexts.cancel),
          ),
          FilledButton(
            key: const Key('purge-confirm'),
            onPressed: () => Navigator.pop(pDialog, true),
            child: ActionLabel(Icons.delete_outline, vTexts.dataPurgeGo),
          ),
        ],
      ),
    );
    if (!(vOk ?? false)) {
      return;
    }
    final vRemoved = await files.purge(clock().subtract(const Duration(days: purgeKeepDays)));
    if (vRemoved > 0) {
      await onPurged();
    }
    vMessenger.hideCurrentSnackBar();
    vMessenger.showSnackBar(
      SnackBar(
        content: Text(vRemoved == 0 ? vTexts.dataPurgeNothing : vTexts.dataPurged(vRemoved)),
      ),
    );
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vTexts.dataPurgeHint(purgeKeepDays), style: Theme.of(pContext).textTheme.bodySmall),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const Key('purge-open'),
          onPressed: () => _purge(pContext),
          icon: const Icon(Icons.delete_sweep_outlined),
          label: Text(vTexts.dataPurgeTitle),
        ),
      ],
    );
  }
}
