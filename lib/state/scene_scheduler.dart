import '../logic/house_plan.dart';
import '../logic/plan_scenes.dart';
import '../logic/scene_schedule.dart';
import '../storage/scene_runs_store.dart';

/// Joue les scènes à heure fixe arrivées à échéance et note leur exécution avant de les jouer : une
/// commande qui échoue n'est pas rejouée en boucle à chaque tour. Renvoie le nombre de commandes
/// échouées et le nombre de scènes jouées.
Future<({int failed, int played})> runDueScenes({
  required HousePlan pPlan,
  required SceneRunsStore pStore,
  required DateTime pNow,
  required Future<int> Function(String pRoom, PlanScene pScene) pRun,
}) async {
  var vRuns = await pStore.load();
  final vDue = dueScenes(pPlan, pNow, vRuns);
  var rFailed = 0;
  for (final (vRoom, vScene) in vDue) {
    vRuns = markSceneRan(vRuns, vRoom, vScene.name, pNow);
    await pStore.save(vRuns);
    rFailed += await pRun(vRoom, vScene);
  }

  return (failed: rFailed, played: vDue.length);
}
