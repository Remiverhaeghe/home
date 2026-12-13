import 'dart:io';

import '../logic/onecta_account.dart';

/// Où vit le compte Onecta : un fichier privé à l'appli sur le téléphone, ou la mémoire. Il ne
/// part dans aucune sauvegarde ni aucun échange : il contient le secret de l'application Daikin.
abstract class OnectaStore {
  Future<OnectaData> load();

  Future<void> save(OnectaData pData);
}

class MemoryOnectaStore implements OnectaStore {
  MemoryOnectaStore([this.saved = const OnectaData()]);

  OnectaData saved;

  @override
  Future<OnectaData> load() async => saved;

  @override
  Future<void> save(OnectaData pData) async => saved = pData;
}

/// Fichier `onecta.json`, écrit sans risque de fichier à moitié écrit.
class FileOnectaStore implements OnectaStore {
  FileOnectaStore(this.file);

  final File file;

  /// Fin de l'écriture en cours : deux enregistrements simultanés (réglage de clim et
  /// rafraîchissement du jeton) partageaient le même fichier temporaire, et le second
  /// échouait à le renommer. Les écritures passent l'une après l'autre.
  Future<void> _last = Future.value();

  @override
  Future<OnectaData> load() async =>
      await file.exists() ? parseOnectaData(await file.readAsString()) : const OnectaData();

  @override
  Future<void> save(OnectaData pData) {
    final rWritten = _last.catchError((Object _) {}).then((_) => _write(pData));
    _last = rWritten;

    return rWritten;
  }

  Future<void> _write(OnectaData pData) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(onectaDataJson(pData), flush: true);
    await vTemp.rename(file.path);
  }
}
