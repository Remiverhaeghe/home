import 'dart:io';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/storage_usage.dart';
import '../storage/background_files.dart';
import '../storage/storage_usage_io.dart';
import 'dashboard_title.dart';
import 'level_style.dart';

/// Place prise par Home sur le téléphone : le total et quatre pastilles (journaux, relevés,
/// sauvegardes, reste), sans rien à lire de plus.
class AboutStorageSection extends StatefulWidget {
  const AboutStorageSection({super.key, required this.files, this.sizes = folderFileSizes});

  final BackgroundFiles files;

  /// Lit la taille des fichiers du dossier ; remplacé dans les tests.
  final Future<Map<String, int>> Function(Directory pFolder) sizes;

  @override
  State<AboutStorageSection> createState() => _AboutStorageSectionState();
}

class _AboutStorageSectionState extends State<AboutStorageSection> {
  StorageUsage? _usage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final vSizes = await widget.sizes(widget.files.folder);
    if (mounted) {
      setState(() => _usage = StorageUsage.fromFiles(vSizes));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLanguage = Localizations.localeOf(pContext).languageCode;
    final vUsage = _usage;
    String size(StorageGroup pGroup) => formatBytes(vUsage?.of(pGroup) ?? 0, pLanguage: vLanguage);
    final vLabels = {
      StorageGroup.logs: (Icons.article_outlined, vTexts.storageLogs),
      StorageGroup.readings: (Icons.thermostat_outlined, vTexts.storageReadings),
      StorageGroup.backups: (Icons.save_alt_outlined, vTexts.storageBackups),
      StorageGroup.other: (Icons.folder_outlined, vTexts.storageOther),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DashboardTitle(icon: Icons.sd_storage_outlined, text: vTexts.storageTitle),
        const SizedBox(height: 8),
        if (vUsage != null) ...[
          Row(
            children: [
              Text(
                formatBytes(vUsage.total, pLanguage: vLanguage),
                key: const Key('storage-total'),
                style: Theme.of(pContext).textTheme.headlineSmall,
              ),
              const SizedBox(width: 12),
              Tooltip(
                message: switch (vUsage.level) {
                  StorageLevel.fine => vTexts.storageFine,
                  StorageLevel.watch => vTexts.storageWatch,
                  StorageLevel.heavy => vTexts.storageHeavy,
                },
                child: Semantics(
                  label: switch (vUsage.level) {
                    StorageLevel.fine => vTexts.storageFine,
                    StorageLevel.watch => vTexts.storageWatch,
                    StorageLevel.heavy => vTexts.storageHeavy,
                  },
                  child: Container(
                    key: Key('storage-light-${vUsage.level.name}'),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: levelStyle(
                        pContext,
                        switch (vUsage.level) {
                          StorageLevel.fine => StateLevel.ok,
                          StorageLevel.watch => StateLevel.watch,
                          StorageLevel.heavy => StateLevel.alert,
                        },
                      ).color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final vEntry in vLabels.entries)
                Chip(
                  key: Key('storage-${vEntry.key.name}'),
                  avatar: Icon(vEntry.value.$1, size: 18),
                  label: Text('${vEntry.value.$2} ${size(vEntry.key)}'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
