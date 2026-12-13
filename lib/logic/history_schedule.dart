/// Récupération planifiée de l'historique des capteurs : une fois par soir, à partir d'une heure
/// choisie, par le service d'arrière-plan. Les règles de décision seulement ; la lecture
/// Bluetooth est dans `background/history_runner.dart`.
library;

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
}) {
  if (pMissing.isEmpty) {
    return (
      title: 'Historique récupéré',
      body: '$pCount relevé(s) ajouté(s) à l\'historique des capteurs.',
    );
  }
  if (pTries < historyMaxTries) {
    return null;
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
