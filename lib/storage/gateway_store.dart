import 'dart:io';

import '../logic/gateway.dart';
import 'atomic_write.dart';

/// Réglage de la passerelle de la maison ; le jeton ne quitte jamais ce fichier (ni journal, ni
/// sauvegarde, ni envoi au PC).
abstract class GatewayStore {
  Future<Gateway> load();

  Future<void> save(Gateway pGateway);
}

class MemoryGatewayStore implements GatewayStore {
  MemoryGatewayStore([this.saved = const Gateway()]);

  Gateway saved;

  @override
  Future<Gateway> load() async => saved;

  @override
  Future<void> save(Gateway pGateway) async => saved = pGateway;
}

/// Nom du fichier, écarté de la sauvegarde et des envois au PC comme `pont-pc.json`.
const gatewayFileName = 'passerelle.json';

/// Fichier `passerelle.json`, écrit sans risque de fichier à moitié écrit.
class FileGatewayStore implements GatewayStore {
  FileGatewayStore(this.file);

  FileGatewayStore.inFolder(Directory pFolder) : file = File('${pFolder.path}/$gatewayFileName');

  final File file;

  @override
  Future<Gateway> load() async {
    try {
      return parseGateway(await file.readAsString());
    } on FileSystemException {
      return const Gateway();
    }
  }

  @override
  Future<void> save(Gateway pGateway) => writeAtomically(file, gatewayJson(pGateway));
}
