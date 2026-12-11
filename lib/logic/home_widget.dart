import 'dart:convert';

import 'rooms.dart';

/// Nombre de pièces que le widget d'écran d'accueil peut afficher : une zone plus grande en montre
/// davantage, jusqu'à cette limite.
const widgetRoomsMax = 6;

/// Nombre d'alertes que le widget affiche sous les pièces.
const widgetAlertsMax = 3;

/// Pièces choisies pour le widget, écrites en JSON ; la liste vide laisse Home choisir.
String widgetRoomsJson(List<String> pRooms) => jsonEncode(pRooms);

/// Relit les pièces choisies ; un fichier abîmé revient au choix automatique (liste vide).
List<String> parseWidgetRooms(String pText) {
  try {
    return [
      for (final vName in jsonDecode(pText) as List<dynamic>)
        if (vName is String && vName.trim().isNotEmpty) vName,
    ];
  } on Object {
    return [];
  }
}

/// Contenu de `widget.json`, lu par le widget Android : les pièces avec leur température et leur
/// humidité du moment. Les pièces de [pChosen] passent d'abord, dans l'ordre choisi ; sans choix,
/// ce sont les premières par ordre alphabétique. [pAlerts] sont les alertes en cours, déjà écrites
/// en français comme dans la notification. [pCurves] donne, par nom de pièce en minuscules, la
/// mini-courbe des dernières 24 h (`courbe`) que lit le widget d'une pièce. Le widget ne fait que
/// l'afficher. [pDecisions] donne, par nom de pièce en minuscules, la dernière décision du plan
/// (`decision`), que le widget d'une pièce montre sous la température.
String widgetJson(
  List<RoomStatus> pRooms,
  DateTime pNow, [
  List<String> pChosen = const [],
  List<String> pAlerts = const [],
  Map<String, List<double>> pCurves = const {},
  Map<String, String> pDecisions = const {},
]) {
  final vByName = {for (final vRoom in pRooms) vRoom.room.toLowerCase(): vRoom};
  final vPicked = [
    for (final vName in pChosen)
      if (vByName[vName.toLowerCase()] != null) vByName[vName.toLowerCase()]!,
  ];
  final vShown = vPicked.isNotEmpty
      ? vPicked
      : ([...pRooms]..sort((pA, pB) => pA.room.toLowerCase().compareTo(pB.room.toLowerCase())));

  return jsonEncode({
    'at': pNow.toIso8601String(),
    'alertes': pAlerts.take(widgetAlertsMax).toList(),
    'pieces': [
      for (final vRoom in vShown.take(widgetRoomsMax))
        {
          'nom': vRoom.room,
          'temp': double.parse(vRoom.temp.toStringAsFixed(1)),
          'hum': vRoom.humidity.round(),
          'courbe': [
            for (final vTemp in pCurves[vRoom.room.toLowerCase()] ?? const <double>[])
              double.parse(vTemp.toStringAsFixed(1)),
          ],
          if (pDecisions[vRoom.room.toLowerCase()] case final String vDecision)
            'decision': vDecision,
        },
    ],
  });
}
