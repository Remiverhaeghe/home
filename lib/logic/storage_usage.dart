/// Place prise par l'appli sur le téléphone, rangée en quatre familles lisibles d'un coup d'œil.
library;

import 'response_times.dart';

enum StorageGroup { logs, readings, backups, other }

/// Famille d'un fichier du dossier de l'appli, d'après son nom.
StorageGroup storageGroupOf(String pName) {
  if (pName.startsWith('journal-') || pName == responseLogName || pName.endsWith('.tmp')) {
    return StorageGroup.logs;
  }
  if (pName == 'capteurs.json' ||
      pName == 'releves_en_attente.jsonl' ||
      pName == 'historique_en_attente.jsonl' ||
      pName == 'piles-historique.json' ||
      pName == 'sante-releves.json') {
    return StorageGroup.readings;
  }
  if (pName.startsWith('home-') || pName.startsWith('derniere-sauvegarde')) {
    return StorageGroup.backups;
  }

  return StorageGroup.other;
}

/// Place prise : à l'aise, à surveiller, importante. Les relevés se gardent tous : ce feu dit
/// seulement quand la place commence à compter, rien n'est jamais effacé pour lui.
enum StorageLevel { fine, watch, heavy }

/// Seuils du feu, en octets : 100 Mo puis 300 Mo.
const storageWatchBytes = 100 * 1024 * 1024;
const storageHeavyBytes = 300 * 1024 * 1024;

StorageLevel storageLevelOf(int pBytes) {
  if (pBytes >= storageHeavyBytes) {
    return StorageLevel.heavy;
  }

  return pBytes >= storageWatchBytes ? StorageLevel.watch : StorageLevel.fine;
}

class StorageUsage {
  const StorageUsage(this.bytes);

  /// Octets par famille ; une famille vide vaut zéro.
  final Map<StorageGroup, int> bytes;

  /// Calcule l'usage d'après la taille de chaque fichier, par nom.
  factory StorageUsage.fromFiles(Map<String, int> pSizes) {
    final vTotals = {for (final vGroup in StorageGroup.values) vGroup: 0};
    for (final vEntry in pSizes.entries) {
      final vGroup = storageGroupOf(vEntry.key);
      vTotals[vGroup] = vTotals[vGroup]! + vEntry.value;
    }

    return StorageUsage(vTotals);
  }

  int of(StorageGroup pGroup) => bytes[pGroup] ?? 0;

  int get total => bytes.values.fold(0, (pSum, pValue) => pSum + pValue);

  StorageLevel get level => storageLevelOf(total);
}

/// « 850 o », « 12,5 Ko », « 3,4 Mo » en français ; « 850 B », « 12.5 KB », « 3.4 MB » en anglais.
String formatBytes(int pBytes, {String pLanguage = 'fr'}) {
  final vEnglish = pLanguage == 'en';
  final vUnits = vEnglish ? const ['B', 'KB', 'MB'] : const ['o', 'Ko', 'Mo'];
  String one(double pValue) {
    final vText = pValue.toStringAsFixed(1);
    final vShort = vText.endsWith('.0') ? vText.substring(0, vText.length - 2) : vText;

    return vEnglish ? vShort : vShort.replaceAll('.', ',');
  }

  if (pBytes < 1024) {
    return '$pBytes ${vUnits[0]}';
  }
  if (pBytes < 1024 * 1024) {
    return '${one(pBytes / 1024)} ${vUnits[1]}';
  }

  return '${one(pBytes / (1024 * 1024))} ${vUnits[2]}';
}
