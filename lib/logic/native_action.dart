import 'dart:convert';

import 'vacation.dart';

/// Ce que l'Android natif (bouton du widget, action de la notification, tuile de réglages rapides,
/// raccourci d'appli) peut demander à Home. Le code natif n'a pas de moteur Dart : il note la
/// demande dans un fichier, Home la lit au tour suivant du service ou au retour dans l'appli.
enum NativeAction {
  away,
  back,

  /// Éteindre toutes les clims allumées (bouton d'une notification).
  acOff,

  /// Lancer le rappel d'aération (bouton d'une notification).
  airing,
}

/// Heure à laquelle prend fin une absence lancée d'un geste, le lendemain.
const awayEndsAtHour = 18;

/// Remontée en température avant la fin d'une absence lancée d'un geste.
const awayPreheat = Duration(hours: 1);

/// Nom d'une action dans le fichier de demandes, lu aussi par le code Kotlin.
String nativeActionName(NativeAction pAction) => pAction.name;

/// Une ligne du fichier de demandes.
String nativeActionLine(NativeAction pAction, DateTime pAt) =>
    jsonEncode({'action': nativeActionName(pAction), 'at': pAt.toIso8601String()});

/// Relit le fichier de demandes ; une ligne abîmée ou d'une action inconnue est ignorée.
List<NativeAction> parseNativeActions(String pText) {
  final rAll = <NativeAction>[];
  for (final vLine in const LineSplitter().convert(pText)) {
    try {
      final vRoot = jsonDecode(vLine);
      if (vRoot is! Map<String, dynamic>) {
        continue;
      }
      for (final vAction in NativeAction.values) {
        if (vAction.name == vRoot['action']) {
          rAll.add(vAction);
        }
      }
    } on FormatException {
      continue;
    }
  }

  return rAll;
}

/// Ce qu'il reste de l'ensemble des demandes : seule la dernière compte, « absent » puis « retour »
/// revient à ne rien faire de plus que « retour ».
NativeAction? lastNativeAction(List<NativeAction> pActions) =>
    pActions.isEmpty ? null : pActions.last;

/// Les demandes qui règlent l'absence : seules « absent » et « retour » s'annulent l'une l'autre.
bool isAbsenceAction(NativeAction pAction) =>
    pAction == NativeAction.away || pAction == NativeAction.back;

/// Absence lancée d'un geste à [pNow] : jusqu'au lendemain à 18 h, maison tenue hors gel.
VacationMode awayVacation(DateTime pNow) => VacationMode(
  from: pNow,
  until: DateTime(pNow.year, pNow.month, pNow.day + 1, awayEndsAtHour),
  preheat: awayPreheat,
);
