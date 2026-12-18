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

/// Ce que donne un fichier `jalon-echeances` venu de Jalon (ou d'Atelier) : les entretiens à
/// ajouter aux rappels, et ceux déjà présents sous le même nom, laissés tels quels.
class UpkeepImport {
  const UpkeepImport({this.added = const [], this.known = 0});

  final List<Reminder> added;
  final int known;
}

/// Relit un fichier `jalon-echeances` (voir docs/echange-jalon.md) : chaque entretien qui revient
/// (`family` à `upkeep`, `everyMonths` supérieur à zéro) devient un rappel au calendrier, repartant
/// de son dernier passage (`last`), ou de [pNow] sans passage noté. Un rappel du même nom déjà
/// présent n'est pas touché ; les garanties ne sont pas des rappels d'entretien. Null quand ce
/// n'est pas un fichier d'échéances, ou quand c'est un export de Home lui-même.
UpkeepImport? planUpkeepImport(String pText, List<Reminder> pExisting, DateTime pNow) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return null;
  }
  if (vRoot is! Map<String, Object?> ||
      vRoot['format'] != 'jalon-echeances' ||
      vRoot['version'] != 1 ||
      vRoot['source'] == 'home') {
    return null;
  }
  final vKnown = {for (final vReminder in pExisting) reminderSlug(vReminder.name)};
  final rAdded = <Reminder>[];
  var rKnown = 0;
  final vItems = vRoot['items'];
  for (final vItem in vItems is List<Object?> ? vItems : const <Object?>[]) {
    if (vItem is! Map<String, Object?> || vItem['family'] != 'upkeep') {
      continue;
    }
    final vName = vItem['name'];
    final vMonths = vItem['everyMonths'];
    final vLast = vItem['last'];
    if (vName is! String || vName.trim().isEmpty || vMonths is! int || vMonths <= 0) {
      continue;
    }
    if (!vKnown.add(reminderSlug(vName))) {
      rKnown++;
      continue;
    }
    rAdded.add(
      Reminder(
        name: vName.trim(),
        everyDays: (vMonths * _daysPerMonth).round(),
        lastDone: (vLast is String ? DateTime.tryParse(vLast) : null) ?? pNow,
      ),
    );
  }

  return UpkeepImport(added: rAdded, known: rKnown);
}
