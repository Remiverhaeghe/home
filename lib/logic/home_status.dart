/// État des sauvegardes de la maison en un coup d'œil : la dernière sauvegarde faite à la main et
/// l'archive automatique, chacune en vert, orange ou rouge, à côté de la santé des lectures.
library;

import 'archive_check.dart';
import 'house_health.dart' show HealthLevel;

/// Au-delà, une sauvegarde faite à la main est jugée ancienne.
const backupStaleDays = 30;

/// Au-delà, l'archive automatique (hebdomadaire) est jugée en retard.
const archiveStaleDays = 14;

enum StatusKind { backup, archive }

/// Un état : de quoi il s'agit, son niveau, et la date de la dernière réussite si on la connaît.
class StatusItem {
  const StatusItem({required this.kind, required this.level, this.at, this.problems = const []});

  final StatusKind kind;
  final HealthLevel level;
  final DateTime? at;

  /// Fichiers défectueux d'une archive mal relue.
  final List<String> problems;
}

/// Sauvegarde à la main : jamais faite ou ancienne, à surveiller ; récente, bonne.
StatusItem backupStatus(DateTime? pLast, DateTime pNow) => StatusItem(
  kind: StatusKind.backup,
  at: pLast,
  level: pLast == null || pNow.difference(pLast).inDays >= backupStaleDays
      ? HealthLevel.warn
      : HealthLevel.ok,
);

/// Archive automatique, null quand elle n'est pas voulue. Une archive jamais écrite ou en retard
/// est à surveiller ; une archive mal relue est mauvaise.
StatusItem? archiveStatus({
  required bool pEnabled,
  required ArchiveReport? pReport,
  required DateTime pNow,
}) {
  if (!pEnabled) {
    return null;
  }
  if (pReport == null) {
    return const StatusItem(kind: StatusKind.archive, level: HealthLevel.warn);
  }
  if (!pReport.ok) {
    return StatusItem(
      kind: StatusKind.archive,
      level: HealthLevel.bad,
      at: pReport.at,
      problems: pReport.problems,
    );
  }

  return StatusItem(
    kind: StatusKind.archive,
    at: pReport.at,
    level: pNow.difference(pReport.at).inDays >= archiveStaleDays
        ? HealthLevel.warn
        : HealthLevel.ok,
  );
}
