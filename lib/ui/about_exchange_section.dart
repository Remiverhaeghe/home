import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/exchange_folder.dart';
import '../logic/home_mode.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import 'action_label.dart';
import 'dashboard_title.dart';

/// Le chemin réel du dossier : `dart:io` ne lit pas une adresse `content://`, que donnerait la
/// méthode recommandée.
// ignore: deprecated_member_use
Future<String?> pickExchangeFolder() => FilePicker.getDirectoryPath();

Future<bool> hasAllFilesAccess() async {
  try {
    return await Permission.manageExternalStorage.isGranted;
  } on Object {
    return false;
  }
}

Future<bool> askAllFilesAccess() async {
  try {
    return (await Permission.manageExternalStorage.request()).isGranted;
  } on Object {
    return false;
  }
}

/// Dossier d'échange entre deux téléphones : le choix du dossier que Syncthing, Nextcloud ou Drive
/// synchronise, l'accès aux fichiers qu'Android demande pour y écrire, et ce que le dernier dépôt ou
/// la dernière lecture a donné. Le relais y dépose ses relevés, l'autre téléphone les relit.
class AboutExchangeSection extends StatefulWidget {
  const AboutExchangeSection({
    super.key,
    required this.files,
    this.detail,
    this.pickFolder = pickExchangeFolder,
    this.hasAccess = hasAllFilesAccess,
    this.askAccess = askAllFilesAccess,
    this.clock = DateTime.now,
  });

  final BackgroundFiles files;
  final DetailLog? detail;
  final Future<String?> Function() pickFolder;
  final Future<bool> Function() hasAccess;
  final Future<bool> Function() askAccess;
  final DateTime Function() clock;

  @override
  State<AboutExchangeSection> createState() => _AboutExchangeSectionState();
}

class _View {
  const _View({
    required this.folder,
    required this.mode,
    required this.reading,
    required this.access,
    required this.state,
  });

  final String? folder;
  final HomeMode mode;
  final bool reading;
  final bool access;
  final ExchangeState state;
}

class _AboutExchangeSectionState extends State<AboutExchangeSection> {
  late Future<_View> _view = _load();

  Future<_View> _load() async => _View(
    folder: await widget.files.exchangeFolder(),
    mode: await widget.files.homeMode(),
    reading: await widget.files.exchangeReadEnabled(),
    access: await widget.hasAccess(),
    state: await widget.files.exchangeState(),
  );

  void _reload() => setState(() {
    _view = _load();
  });

  Future<void> _choose() async {
    final vPath = await widget.pickFolder();
    if (vPath == null) {
      return;
    }
    await widget.files.setExchangeFolder(vPath);
    await widget.detail?.note('echange', 'dossier d\'échange choisi');
    _reload();
  }

  Future<void> _remove() async {
    await widget.files.setExchangeFolder(null);
    await widget.detail?.note('echange', 'dossier d\'échange retiré');
    _reload();
  }

  Future<void> _allow() async {
    final vGranted = await widget.askAccess();
    await widget.detail?.note(
      'echange',
      'accès à tous les fichiers : ${vGranted ? 'accordé' : 'refusé'}',
    );
    _reload();
  }

  Future<void> _switchReading(bool pOn) async {
    await widget.files.setExchangeReadEnabled(pOn: pOn);
    await widget.detail?.note('echange', 'lecture des autres appareils : ${pOn ? 'oui' : 'non'}');
    _reload();
  }

  String _ago(AppLocalizations pTexts, DateTime? pAt) {
    if (pAt == null) {
      return pTexts.exchangeNever;
    }
    final vMinutes = widget.clock().difference(pAt).inMinutes;

    return vMinutes < 90
        ? pTexts.exchangeAgoMinutes(vMinutes < 0 ? 0 : vMinutes)
        : pTexts.exchangeAgoHours(vMinutes ~/ 60);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return FutureBuilder<_View>(
      future: _view,
      builder: (pContext, pSnapshot) {
        final vView = pSnapshot.data;
        if (vView == null) {
          return const SizedBox.shrink();
        }
        final vState = vView.state;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.swap_horiz, text: vTexts.exchangeTitle),
            const SizedBox(height: 8),
            Text(
              vView.mode == HomeMode.relay ? vTexts.exchangeRelayHint : vTexts.exchangeNormalHint,
            ),
            const SizedBox(height: 8),
            Text(
              vView.folder == null ? vTexts.exchangeNoFolder : vTexts.exchangeFolder(vView.folder!),
              key: const Key('exchange-folder'),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  key: const Key('exchange-pick'),
                  onPressed: _choose,
                  child: ActionLabel(Icons.download, vTexts.exchangePick),
                ),
                if (vView.folder != null)
                  OutlinedButton(
                    key: const Key('exchange-remove'),
                    onPressed: _remove,
                    child: ActionLabel(Icons.delete_outline, vTexts.exchangeRemove),
                  ),
              ],
            ),
            if (vView.folder != null && !vView.access) ...[
              const SizedBox(height: 8),
              Text(vTexts.exchangeAccessMissing),
              const SizedBox(height: 4),
              FilledButton(
                key: const Key('exchange-access'),
                onPressed: _allow,
                child: ActionLabel(Icons.check, vTexts.exchangeAccessAllow),
              ),
            ],
            if (vView.folder != null)
              SwitchListTile(
                key: const Key('exchange-read'),
                contentPadding: EdgeInsets.zero,
                title: Text(vTexts.exchangeReadTitle),
                subtitle: Text(vTexts.exchangeReadHint),
                value: vView.reading,
                onChanged: _switchReading,
              ),
            if (vView.folder != null) ...[
              Text(vTexts.exchangeLastPublish(_ago(vTexts, vState.lastPublish))),
              Text(vTexts.exchangeLastRead(_ago(vTexts, vState.lastRead))),
              if (vState.lastRelayReading != null)
                Text(
                  vTexts.exchangeRelayReading(_ago(vTexts, vState.lastRelayReading)),
                  key: const Key('exchange-relay-reading'),
                ),
              if (vState.lastError != null)
                Text(
                  vTexts.exchangeError(vState.lastError!),
                  key: const Key('exchange-error'),
                  style: TextStyle(color: Theme.of(pContext).colorScheme.error),
                ),
            ],
          ],
        );
      },
    );
  }
}
