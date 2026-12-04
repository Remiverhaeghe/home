import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_scenes.dart';
import 'package:home/logic/scene_schedule.dart';

HousePlan _plan() {
  var vPlan = const HousePlan();
  vPlan = addRoomTo(vPlan, name: 'Salon', floor: 0, width: 6000, depth: 4000).$1;
  vPlan = addRoomTo(vPlan, name: 'Chambre', floor: 1, width: 3000, depth: 4000).$1;
  vPlan = saveSceneIn(
    vPlan,
    'Salon',
    const PlanScene(name: 'Matin', on: true, setpoint: 21, at: 390),
  );
  vPlan = saveSceneIn(vPlan, 'Chambre', const PlanScene(name: 'Nuit', on: false));

  return vPlan;
}

void main() {
  final vPlan = _plan();

  test('avant l\'heure, rien ; à l\'heure, la scène est due', () {
    expect(dueScenes(vPlan, DateTime(2026, 12, 7, 6, 29), const {}), isEmpty);

    final vDue = dueScenes(vPlan, DateTime(2026, 12, 7, 6, 30), const {});

    expect(vDue.map((pEntry) => (pEntry.$1, pEntry.$2.name)), [('Salon', 'Matin')]);
  });

  test('une scène sans heure n\'est jamais due', () {
    expect(
      dueScenes(vPlan, DateTime(2026, 12, 7, 23), const {}).map((pEntry) => pEntry.$2.name),
      isNot(contains('Nuit')),
    );
  });

  test('rattrapée jusqu\'à deux heures plus tard, sautée ensuite', () {
    expect(dueScenes(vPlan, DateTime(2026, 12, 7, 8, 30), const {}), hasLength(1));
    expect(dueScenes(vPlan, DateTime(2026, 12, 7, 8, 31), const {}), isEmpty);
  });

  test('déjà jouée aujourd\'hui : pas rejouée ; le lendemain : due de nouveau', () {
    final vRan = markSceneRan(const {}, 'Salon', 'Matin', DateTime(2026, 12, 7, 6, 31));

    expect(dueScenes(vPlan, DateTime(2026, 12, 7, 7), vRan), isEmpty);
    expect(dueScenes(vPlan, DateTime(2026, 12, 8, 6, 45), vRan), hasLength(1));
  });

  test('les jours passés sont oubliés du fichier', () {
    final vRan = markSceneRan(
      {sceneRunKey('Salon', 'Matin'): '2026-12-06', sceneRunKey('Cuisine', 'Soir'): '2026-12-07'},
      'Salon',
      'Matin',
      DateTime(2026, 12, 7, 6, 31),
    );

    expect(vRan, {
      sceneRunKey('Cuisine', 'Soir'): '2026-12-07',
      sceneRunKey('Salon', 'Matin'): '2026-12-07',
    });
  });

  test('la clé ne tient pas compte de la casse du nom de la scène', () {
    expect(sceneRunKey('Salon', 'MATIN'), sceneRunKey('Salon', 'matin'));
  });
}
