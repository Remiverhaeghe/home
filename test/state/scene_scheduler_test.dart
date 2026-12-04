import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_scenes.dart';
import 'package:home/state/scene_scheduler.dart';
import 'package:home/storage/scene_runs_store.dart';

void main() {
  HousePlan plan() {
    var vPlan = addRoomTo(const HousePlan(), name: 'Salon', floor: 0, width: 6000, depth: 4000).$1;
    vPlan = saveSceneIn(vPlan, 'Salon', const PlanScene(name: 'Matin', on: true, at: 390));

    return vPlan;
  }

  test('la scène due est jouée une fois, notée avant d\'être jouée', () async {
    final vStore = MemorySceneRunsStore();
    final vPlayed = <String>[];
    var vSavedBefore = false;
    Future<int> run(String pRoom, PlanScene pScene) async {
      vSavedBefore = vStore.saved.isNotEmpty;
      vPlayed.add('$pRoom/${pScene.name}');

      return 2;
    }

    final vFirst = await runDueScenes(
      pPlan: plan(),
      pStore: vStore,
      pNow: DateTime(2026, 12, 7, 6, 40),
      pRun: run,
    );
    final vSecond = await runDueScenes(
      pPlan: plan(),
      pStore: vStore,
      pNow: DateTime(2026, 12, 7, 6, 45),
      pRun: run,
    );

    expect(vPlayed, ['Salon/Matin']);
    expect(vSavedBefore, isTrue);
    expect((vFirst.played, vFirst.failed), (1, 2));
    expect((vSecond.played, vSecond.failed), (0, 0));
  });

  test('sans scène due, rien n\'est écrit', () async {
    final vStore = MemorySceneRunsStore();

    final vResult = await runDueScenes(
      pPlan: plan(),
      pStore: vStore,
      pNow: DateTime(2026, 12, 7, 5),
      pRun: (_, _) async => 0,
    );

    expect(vResult.played, 0);
    expect(vStore.saved, isEmpty);
  });
}
