import 'dart:convert';
import 'dart:io';

import 'atomic_write.dart';

/// Nom du fichier qui réunit les réglages du relevé en arrière-plan.
const backgroundSettingsName = 'reglages-arriere-plan.json';

/// Anciens petits fichiers de réglage, un par valeur, repris dans [backgroundSettingsName].
const legacyBackgroundSettings = [
  'resume_actif.txt',
  'resume_heure.txt',
  'bilan_soir_actif.txt',
  'bilan_soir_heure.txt',
  'bilan_semaine_actif.txt',
  'historique_planifie_actif.txt',
  'historique_planifie_heure.txt',
  'heures-silencieuses.txt',
  'mode-appareil.txt',
  'releve_intervalle.txt',
  'archive_actif.txt',
  'echange-dossier.txt',
  'echange-lecture.txt',
  'premier_lancement.txt',
];

/// Réglages réunis dans un seul fichier JSON, chacun sous le nom de son ancien fichier. Seule
/// l'appli les écrit ; le service d'arrière-plan les relit à chaque usage, sans les garder en
/// mémoire. Les anciens fichiers sont repris une fois, à la première lecture, puis effacés.
class SettingsGroup {
  SettingsGroup(this.folder, {this.name = backgroundSettingsName, this.legacy = const []});

  final Directory folder;
  final String name;

  /// Anciens fichiers à reprendre ; une valeur déjà dans le groupe l'emporte toujours.
  final List<String> legacy;

  File get file => File('${folder.path}/$name');

  /// Lectures et écritures de ce processus, par fichier, l'une après l'autre : deux réglages
  /// changés ensemble ne s'écrasent pas, même par deux instances du même dossier.
  static final Map<String, Future<void>> _queues = {};

  Future<T> _inQueue<T>(Future<T> Function() pWork) {
    final vBefore = _queues[file.path] ?? Future<void>.value();
    final rDone = vBefore.catchError((Object _) {}).then((_) => pWork());
    _queues[file.path] = rDone.then<void>((_) {}, onError: (Object _) {});

    return rDone;
  }

  Future<Map<String, String>> _readRaw() async {
    // Pas encore de réglage : rien à attendre
    if (!file.existsSync()) {
      return {};
    }
    try {
      final vRoot = jsonDecode(await file.readAsString());
      if (vRoot is Map<String, dynamic>) {
        return {
          for (final vEntry in vRoot.entries)
            if (vEntry.value is String) vEntry.key: vEntry.value as String,
        };
      }
    } on FileSystemException {
      // Pas encore de fichier : tout vient des anciens, s'il y en a
    } on FormatException {
      // Fichier abîmé : les réglages repartent de leurs valeurs par défaut
    }

    return {};
  }

  /// Valeurs du groupe et anciens fichiers encore présents, dont les valeurs sont reportées quand
  /// le groupe ne les a pas déjà.
  Future<(Map<String, String>, List<File>)> _load() async {
    final vValues = await _readRaw();
    final vFound = <File>[];
    // Quatorze petits fichiers au plus, vus une fois par dossier : lus d'un coup, sans attente
    for (final vName in legacy) {
      final vOld = File('${folder.path}/$vName');
      if (!vOld.existsSync()) {
        continue;
      }
      vFound.add(vOld);
      if (!vValues.containsKey(vName)) {
        try {
          vValues[vName] = vOld.readAsStringSync();
        } on FileSystemException {
          // Effacé entre-temps par l'autre processus : déjà repris
        }
      }
    }

    return (vValues, vFound);
  }

  /// Écrit le groupe, puis efface les anciens fichiers qu'il reprend.
  Future<void> _save(Map<String, String> pValues, List<File> pLegacy) async {
    await writeAtomically(file, jsonEncode(pValues));
    for (final vOld in pLegacy) {
      try {
        await vOld.delete();
      } on FileSystemException {
        // Déjà effacé
      }
    }
  }

  /// Dossiers dont les anciens fichiers ont déjà été repris par ce processus : la reprise ne se
  /// cherche qu'une fois, chaque lecture ne coûte ensuite qu'une lecture de fichier.
  static final Set<String> _migrated = {};

  /// Tous les réglages, anciens fichiers compris ; ceux-ci sont reportés dans le groupe puis
  /// effacés, en une seule écriture. Une lecture n'attend jamais la file des écritures : une
  /// écriture qui traîne ne bloque pas l'appli (ni un test).
  Future<Map<String, String>> read() async {
    if (legacy.isEmpty || _migrated.contains(file.path)) {
      return _readRaw();
    }
    final (vValues, vLegacy) = await _load();
    if (vLegacy.isNotEmpty) {
      // Deux reprises en même temps écrivent les mêmes valeurs ; l'effacement tolère l'absence
      await _save(vValues, vLegacy);
    }
    _migrated.add(file.path);

    return vValues;
  }

  Future<String?> value(String pKey) async => (await read())[pKey];

  /// Change un réglage ; null le retire. Les écritures passent l'une après l'autre.
  Future<void> put(String pKey, String? pValue) => _inQueue(() async {
    final vValues = await read();
    if (pValue == null) {
      vValues.remove(pKey);
    } else {
      vValues[pKey] = pValue;
    }
    await writeAtomically(file, jsonEncode(vValues));
  });

  GroupedEntry entry(String pKey) => GroupedEntry(this, pKey);
}

/// Un réglage du groupe, avec les gestes d'un petit fichier : présent ou non, lu, écrit, effacé.
class GroupedEntry {
  const GroupedEntry(this.group, this.key);

  final SettingsGroup group;
  final String key;

  Future<bool> exists() async => await group.value(key) != null;

  /// Lève [PathNotFoundException] quand le réglage n'existe pas, comme un fichier absent.
  Future<String> readAsString() async {
    final vValue = await group.value(key);
    if (vValue == null) {
      throw PathNotFoundException('${group.file.path}#$key', const OSError('absent', 2));
    }

    return vValue;
  }

  /// [flush] est gardé pour la même écriture qu'un fichier : le groupe s'écrit toujours en entier.
  Future<GroupedEntry> writeAsString(String pText, {bool flush = false}) async {
    await group.put(key, pText);

    return this;
  }

  Future<GroupedEntry> delete() async {
    await group.put(key, null);

    return this;
  }
}
