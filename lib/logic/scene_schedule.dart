/// Scènes à heure fixe : une scène de pièce qui a une heure se joue une fois par jour, à partir de
/// cette heure. Si le téléphone était éteint ou l'appli fermée, elle se rattrape jusqu'à
/// [sceneCatchUp] plus tard ; passé ce délai, la scène est sautée pour aujourd'hui (allumer les
/// clims à 6 h 30 n'a plus de sens à 14 h).
library;

import 'house_plan.dart';
import 'plan_scenes.dart';

/// Retard maximal toléré pour jouer une scène à heure fixe.
const sceneCatchUp = Duration(hours: 2);

/// Clé d'une scène dans le fichier des dernières exécutions.
String sceneRunKey(String pRoom, String pScene) => '$pRoom|${pScene.toLowerCase()}';

String _dayKey(DateTime pAt) =>
    '${pAt.year.toString().padLeft(4, '0')}-${pAt.month.toString().padLeft(2, '0')}-'
    '${pAt.day.toString().padLeft(2, '0')}';

/// Scènes à jouer maintenant : l'heure est passée, le retard est toléré et elles n'ont pas déjà
/// été jouées aujourd'hui. [pLastRuns] donne, par clé, le jour de la dernière exécution.
List<(String room, PlanScene scene)> dueScenes(
  HousePlan pPlan,
  DateTime pNow,
  Map<String, String> pLastRuns,
) {
  final vMinutes = pNow.hour * 60 + pNow.minute;
  final rDue = <(String, PlanScene)>[];
  for (final vRoom in pPlan.rooms) {
    for (final vScene in vRoom.scenes) {
      final vAt = vScene.at;
      if (vAt == null ||
          vMinutes < vAt ||
          vMinutes - vAt > sceneCatchUp.inMinutes ||
          pLastRuns[sceneRunKey(vRoom.name, vScene.name)] == _dayKey(pNow)) {
        continue;
      }
      rDue.add((vRoom.name, vScene));
    }
  }

  return rDue;
}

/// Dernières exécutions une fois la scène jouée aujourd'hui ; les jours passés sont oubliés pour
/// que le fichier ne grossisse pas.
Map<String, String> markSceneRan(
  Map<String, String> pLastRuns,
  String pRoom,
  String pScene,
  DateTime pNow,
) => {
  for (final vEntry in pLastRuns.entries)
    if (vEntry.value == _dayKey(pNow)) vEntry.key: vEntry.value,
  sceneRunKey(pRoom, pScene): _dayKey(pNow),
};
