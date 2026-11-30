import 'dart:io';

import '../logic/chantier_shopping.dart';

/// Où vit la liste de courses reçue d'Atelier : un fichier sur le téléphone, ou la mémoire.
abstract class CourseListStore {
  Future<List<CourseLine>> load();

  Future<void> save(List<CourseLine> pLines);
}

class MemoryCourseListStore implements CourseListStore {
  MemoryCourseListStore([this.saved = const []]);

  List<CourseLine> saved;

  @override
  Future<List<CourseLine>> load() async => saved;

  @override
  Future<void> save(List<CourseLine> pLines) async => saved = pLines;
}

/// Fichier `courses-chantier.json`, écrit sans risque de fichier à moitié écrit.
class FileCourseListStore implements CourseListStore {
  FileCourseListStore(this.file);

  final File file;

  @override
  Future<List<CourseLine>> load() async =>
      await file.exists() ? parseCourseList(await file.readAsString()) : const [];

  @override
  Future<void> save(List<CourseLine> pLines) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(courseListJson(pLines), flush: true);
    await vTemp.rename(file.path);
  }
}
