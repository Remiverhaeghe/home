import 'dart:convert';

import 'backup.dart';

/// Résultat de la relecture d'une archive juste après son écriture.
class ArchiveReport {
  const ArchiveReport({
    required this.at,
    required this.files,
    this.problems = const [],
  });

  final DateTime at;

  /// Nombre de fichiers que l'archive contient une fois relue.
  final int files;

  /// Fichiers manquants ou différents de l'original ; « archive » quand tout est illisible.
  final List<String> problems;

  bool get ok => problems.isEmpty;
}

/// Ce qui ne va pas dans [pText] par rapport aux fichiers qu'on voulait y ranger : l'archive
/// n'est digne de confiance que si chaque fichier ressort identique.
List<String> archiveProblems(String pText, Map<String, String> pOriginals) {
  final vBackup = parseBackup(pText).backup;
  if (vBackup == null) {
    return ['archive'];
  }

  return [
    for (final vEntry in pOriginals.entries)
      if (vBackup.files[vEntry.key] != vEntry.value) vEntry.key,
  ];
}

String archiveReportJson(ArchiveReport pReport) => jsonEncode({
  'at': pReport.at.toIso8601String(),
  'files': pReport.files,
  'problems': pReport.problems,
});

/// Relit le rapport ; null quand il est absent ou abîmé.
ArchiveReport? parseArchiveReport(String pText) {
  try {
    final vRoot = jsonDecode(pText);
    if (vRoot is! Map<String, dynamic>) {
      return null;
    }
    final vAt = DateTime.tryParse('${vRoot['at']}');
    final vFiles = vRoot['files'];
    final vProblems = vRoot['problems'];
    if (vAt == null || vFiles is! int || vProblems is! List) {
      return null;
    }

    return ArchiveReport(
      at: vAt,
      files: vFiles,
      problems: [for (final vProblem in vProblems) '$vProblem'],
    );
  } on FormatException {
    return null;
  }
}
