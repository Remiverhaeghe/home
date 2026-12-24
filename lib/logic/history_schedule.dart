/// Récupération planifiée de l'historique des capteurs : une fois par soir, à partir d'une heure
/// choisie, par le service d'arrière-plan. Les règles de décision seulement ; la lecture
/// Bluetooth est dans `background/history_runner.dart`.
library;

import 'dart:convert';

import 'tp357s.dart';

/// Heures proposées pour lancer la récupération.
const historyHourChoices = [17, 18, 19, 20, 21, 22];

/// Heure par défaut : 19 h.
const historyDefaultHour = 19;

/// Essais par jour quand un capteur n'a pas répondu : au-delà, on attend le lendemain.
const historyMaxTries = 3;

/// Vrai quand la récupération est due : l'heure choisie est passée, rien n'a abouti aujourd'hui et
/// il reste des essais.
bool historyFetchDue(
  DateTime pNow, {
  required int pHour,
  DateTime? pLastDone,
  int pTriesToday = 0,
}) {
  if (pNow.hour < pHour || pTriesToday >= historyMaxTries) {
    return false;
  }

  return pLastDone == null ||
      pLastDone.year != pNow.year ||
      pLastDone.month != pNow.month ||
      pLastDone.day != pNow.day;
}

/// Ligne du fichier des essais : le jour, puis le nombre d'essais déjà faits ce jour-là.
String historyTriesLine(DateTime pNow, int pTries) => '${_day(pNow)} $pTries';

/// Nombre d'essais déjà faits le jour de [pNow] d'après [pLine] ; 0 pour un autre jour ou une
/// ligne illisible.
int historyTriesOf(String? pLine, DateTime pNow) {
  final vParts = (pLine ?? '').trim().split(' ');
  if (vParts.length != 2 || vParts.first != _day(pNow)) {
    return 0;
  }

  return int.tryParse(vParts.last) ?? 0;
}

/// Ligne du fichier des capteurs déjà relus ce jour-là : le jour, puis le nom du capteur.
String historyDoneLine(DateTime pNow, String pName) => '${_day(pNow)} $pName';

/// Noms des capteurs déjà relus le jour de [pNow] d'après le contenu [pContent] du fichier.
Set<String> historyDoneOf(String? pContent, DateTime pNow) {
  final vDay = _day(pNow);
  final rNames = <String>{};
  for (final vLine in (pContent ?? '').split('\n')) {
    if (vLine.startsWith('$vDay ') && vLine.length > vDay.length + 1) {
      rNames.add(vLine.substring(vDay.length + 1));
    }
  }

  return rNames;
}

/// Notification de fin de récupération : un bilan quand tout est rangé, un avertissement quand un
/// capteur n'a pas répondu après le dernier essai du jour. Rien tant qu'il reste des essais.
({String title, String body})? historyNotice({
  required int pCount,
  required List<String> pMissing,
  required int pTries,
  String pLanguage = 'fr',
}) {
  final vEnglish = pLanguage == 'en';
  if (pMissing.isEmpty) {
    return vEnglish
        ? (
            title: 'History recovered',
            body: '$pCount reading(s) added to the sensor history.',
          )
        : (
            title: 'Historique récupéré',
            body: '$pCount relevé(s) ajouté(s) à l\'historique des capteurs.',
          );
  }
  if (pTries < historyMaxTries) {
    return null;
  }

  if (vEnglish) {
    return (
      title: pMissing.length == 1
          ? 'One sensor did not deliver its history'
          : '${pMissing.length} sensors did not deliver their history',
      body:
          '${pMissing.join(', ')}: no answer after $historyMaxTries tries. Trying again '
          'tomorrow evening; move the sensor closer to the phone if it keeps happening.',
    );
  }

  return (
    title: pMissing.length == 1
        ? 'Un capteur n\'a pas livré son historique'
        : '${pMissing.length} capteurs n\'ont pas livré leur historique',
    body:
        '${pMissing.join(', ')} : sans réponse après $historyMaxTries essais. Nouvelle tentative '
        'demain soir ; rapproche le capteur du téléphone si ça se répète.',
  );
}

String _day(DateTime pDate) =>
    '${pDate.year}-${pDate.month.toString().padLeft(2, '0')}-${pDate.day.toString().padLeft(2, '0')}';

/// Fenêtres du soir : 24 heures et 1 heure, assez pour combler la journée sans relire 20 jours.
const historyDailyWindows = [1440, 60];

/// Au-delà de ce délai depuis la dernière récupération, on relit tout (téléphone resté éteint,
/// capteur neuf) ; en deçà, 24 heures suffisent.
const historyGapLimit = Duration(hours: 36);

/// Fenêtres à demander : toutes ([tp357sWindows]) la première fois ou après un trou, sinon les
/// fenêtres du soir.
List<int> historyWindows(DateTime pNow, DateTime? pLastDone) =>
    pLastDone == null || pNow.difference(pLastDone) > historyGapLimit
    ? tp357sWindows
    : historyDailyWindows;

/// Absence au-delà de laquelle, quand les capteurs répondent de nouveau, le service relit leur
/// mémoire pour combler le trou sans attendre le soir.
const catchUpMinOutage = Duration(hours: 1);

/// Vrai quand une interruption de [pOutage] mérite un rattrapage de l'historique.
bool catchUpDue(Duration pOutage) => pOutage >= catchUpMinOutage;

/// Fenêtres à demander pour couvrir [pOutage] : la plus petite des fenêtres du TP357S qui couvre
/// l'absence (la plus grande sinon), puis la dernière heure pour la précision.
List<int> catchUpWindows(Duration pOutage) {
  final vMinutes = pOutage.inMinutes;
  final vSorted = [...tp357sWindows]..sort();
  final vCover = vSorted.firstWhere((pWindow) => pWindow >= vMinutes, orElse: () => vSorted.last);

  return vCover == 60 ? const [60] : [vCover, 60];
}

/// Lignes du journal des erreurs pour un rattrapage : le début et le bilan, pour qu'on le retrouve
/// dans le rapport de problème.
String catchUpStartEntry(String pStamp, String pOutage, List<int> pWindows) =>
    '$pStamp Historique : rattrapage après $pOutage d\'absence (fenêtres ${pWindows.join(', ')} min)';

String catchUpEndEntry(String pStamp, int pCount, List<String> pMissing) => pMissing.isEmpty
    ? '$pStamp Historique : rattrapage fini, $pCount relevé(s) ajouté(s)'
    : '$pStamp Historique : rattrapage incomplet, $pCount relevé(s) ajouté(s), sans réponse : '
          '${pMissing.join(', ')}';

/// Dernier rattrapage de l'historique, montré dans « Santé du relevé ».
class CatchUpResult {
  const CatchUpResult({
    required this.at,
    required this.outage,
    required this.count,
    this.missing = const [],
  });

  final DateTime at;

  /// Durée de l'absence, déjà écrite (« 10 h 20 »).
  final String outage;
  final int count;

  /// Capteurs qui n'ont pas livré leur mémoire.
  final List<String> missing;
}

String catchUpJson(CatchUpResult pResult) => jsonEncode({
  'at': pResult.at.toIso8601String(),
  'outage': pResult.outage,
  'count': pResult.count,
  'missing': pResult.missing,
});

/// Dernier rattrapage lu dans [pText] ; null pour un texte absent ou illisible.
CatchUpResult? parseCatchUp(String? pText) {
  if (pText == null || pText.trim().isEmpty) {
    return null;
  }
  try {
    final vRoot = jsonDecode(pText) as Map<String, Object?>;
    final vAt = DateTime.tryParse(vRoot['at'] as String? ?? '');
    if (vAt == null) {
      return null;
    }

    return CatchUpResult(
      at: vAt,
      outage: vRoot['outage'] as String? ?? '',
      count: (vRoot['count'] as num?)?.toInt() ?? 0,
      missing: [for (final vName in vRoot['missing'] as List? ?? const []) '$vName'],
    );
  } on FormatException {
    return null;
  } on TypeError {
    return null;
  }
}
