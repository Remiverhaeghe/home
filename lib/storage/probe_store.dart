import 'dart:io';

import '../logic/probes.dart';

/// Où vit le journal des sondes : `sondes.json` sur le téléphone, ou la mémoire dans les tests.
abstract class ProbeStore {
  Future<ProbeLog> load();

  Future<void> save(ProbeLog pLog);
}

class MemoryProbeStore implements ProbeStore {
  MemoryProbeStore([this.saved = const ProbeLog()]);

  ProbeLog saved;

  @override
  Future<ProbeLog> load() async => saved;

  @override
  Future<void> save(ProbeLog pLog) async => saved = pLog;
}

class FileProbeStore implements ProbeStore {
  FileProbeStore(this.file);

  final File file;

  @override
  Future<ProbeLog> load() async =>
      await file.exists() ? parseProbeLog(await file.readAsString()) : const ProbeLog();

  @override
  Future<void> save(ProbeLog pLog) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(probeLogJson(pLog), flush: true);
    await vTemp.rename(file.path);
  }
}
