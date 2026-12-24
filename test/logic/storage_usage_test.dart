import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/storage_usage.dart';

void main() {
  test('chaque fichier tombe dans sa famille', () {
    expect(storageGroupOf('journal-detail.txt'), StorageGroup.logs);
    expect(storageGroupOf('temps-reponse.txt'), StorageGroup.logs);
    expect(storageGroupOf('capteurs.json'), StorageGroup.readings);
    expect(storageGroupOf('home-2026-12-24.json'), StorageGroup.backups);
    expect(storageGroupOf('derniere-sauvegarde.txt'), StorageGroup.backups);
    expect(storageGroupOf('maison.json'), StorageGroup.other);
  });

  test('l\'usage additionne par famille et au total', () {
    final vUsage = StorageUsage.fromFiles({
      'journal-erreurs.txt': 100,
      'journal-detail.txt': 300,
      'capteurs.json': 5000,
      'maison.json': 40,
    });

    expect(vUsage.of(StorageGroup.logs), 400);
    expect(vUsage.of(StorageGroup.readings), 5000);
    expect(vUsage.of(StorageGroup.backups), 0);
    expect(vUsage.total, 5440);
  });

  test('les tailles s\'écrivent en o, Ko, Mo, avec la virgule en français', () {
    expect(formatBytes(850), '850 o');
    expect(formatBytes(12800), '12,5 Ko');
    expect(formatBytes(2048), '2 Ko');
    expect(formatBytes(3565158), '3,4 Mo');
    expect(formatBytes(12800, pLanguage: 'en'), '12.5 KB');
    expect(formatBytes(5, pLanguage: 'en'), '5 B');
  });

  test('le feu de place suit les seuils de 100 Mo et 300 Mo', () {
    expect(storageLevelOf(0), StorageLevel.fine);
    expect(storageLevelOf(storageWatchBytes - 1), StorageLevel.fine);
    expect(storageLevelOf(storageWatchBytes), StorageLevel.watch);
    expect(storageLevelOf(storageHeavyBytes), StorageLevel.heavy);
    expect(StorageUsage.fromFiles({'capteurs.json': storageWatchBytes}).level, StorageLevel.watch);
  });
}
