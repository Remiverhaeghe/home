import 'dart:convert';

import 'reminders.dart';

/// Jours moyens d'un mois, pour convertir une périodicité en jours en mois.
const _daysPerMonth = 30.4375;

/// Identifiant stable d'un rappel : le nom en minuscules, sans accent, tirets entre les mots.
String reminderSlug(String pName) {
  const vFrom = 'àâäçéèêëîïôöùûüÿ';
  const vTo = 'aaaceeeeiioouuuy';
  final vBuffer = StringBuffer();
  for (final vRune in pName.toLowerCase().runes) {
    final vChar = String.fromCharCode(vRune);
    final vIndex = vFrom.indexOf(vChar);
    vBuffer.write(vIndex >= 0 ? vTo[vIndex] : vChar);
  }

  return vBuffer
      .toString()
      .replaceAll(RegExp('[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
}

/// Écrit les rappels au calendrier au format `jalon-echeances` (voir docs/echange-jalon.md). Les
/// rappels d'usage du poêle n'ont pas de date et restent dans Home.
String upkeepExportJson(List<Reminder> pReminders, DateTime pNow) {
  final vItems = <Map<String, Object>>[];
  for (final vReminder in pReminders) {
    final vSlug = reminderSlug(vReminder.name);
    if (vReminder.byUsage || vSlug.isEmpty) {
      continue;
    }
    final vMonths = (vReminder.everyDays / _daysPerMonth).round().clamp(1, 1000);
    final vDone = vReminder.lastDone;
    vItems.add({
      'id': 'home:$vSlug',
      'family': 'upkeep',
      'name': vReminder.name,
      'everyMonths': vMonths,
      'last': _day(vDone),
    });
  }
  final vDay = _day(pNow);

  return const JsonEncoder.withIndent('  ').convert({
    'format': 'jalon-echeances',
    'version': 1,
    'source': 'home',
    'exportedAt': vDay,
    'items': vItems,
  });
}

String _day(DateTime pDate) =>
    '${pDate.year.toString().padLeft(4, '0')}-${pDate.month.toString().padLeft(2, '0')}-'
    '${pDate.day.toString().padLeft(2, '0')}';
