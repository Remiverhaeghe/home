import 'dart:io';

import '../logic/onecta_account.dart';
import 'atomic_write.dart';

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
  Future<void> save(OnectaData pData) => writeAtomically(file, onectaDataJson(pData));
}
