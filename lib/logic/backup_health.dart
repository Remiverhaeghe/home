/// Santé des sauvegardes : depuis quand n'y en a-t-il pas eu, et quels fichiers de données
/// Home ne sait plus relire.
library;

import 'dart:convert';

import 'notice_texts.dart';

/// Jours sans sauvegarde à partir desquels Home le signale.
const backupStaleDays = 30;

/// Jours écoulés depuis la dernière sauvegarde, null s'il n'y en a jamais eu.
int? backupAgeDays(DateTime? pLast, DateTime pNow) {
  if (pLast == null) {
    return null;
  }
  final vFrom = DateTime(pLast.year, pLast.month, pLast.day);
  final vTo = DateTime(pNow.year, pNow.month, pNow.day);

  return vTo.difference(vFrom).inDays.clamp(0, 100000);
}

/// Vrai quand il n'y a jamais eu de sauvegarde ou qu'elle date de plus de [backupStaleDays] jours.
bool backupStale(DateTime? pLast, DateTime pNow) {
  final vAge = backupAgeDays(pLast, pNow);

  return vAge == null || vAge > backupStaleDays;
}

/// Noms des fichiers dont le contenu n'est pas du JSON : l'appli les ignore au chargement, la
/// sauvegarde les écarterait.
List<String> unreadableFiles(Map<String, String> pFiles) {
  final rNames = <String>[];
  for (final vEntry in pFiles.entries) {
    try {
      jsonDecode(vEntry.value);
    } on FormatException {
      rNames.add(vEntry.key);
    }
  }
  rNames.sort();

  return rNames;
}

/// Phrase du bilan du dimanche soir quand la sauvegarde manque ou date de plus de
/// [backupStaleDays] jours ; null sinon et les autres jours, pour ne pas répéter le rappel chaque soir.
String? backupReminder(
  DateTime? pLast,
  DateTime pNow, {
  NoticeTexts pTexts = const FrenchNoticeTexts(),
}) {
  if (pNow.weekday != DateTime.sunday || !backupStale(pLast, pNow)) {
    return null;
  }
  final vAge = backupAgeDays(pLast, pNow);

  return vAge == null ? pTexts.backupNever : pTexts.backupAge(vAge);
}
