import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_scenes.dart';

HousePlan _plan() {
  var vPlan = const HousePlan();
  vPlan = addRoomTo(vPlan, name: 'Salon', floor: 0, width: 6000, depth: 4000).$1;
  vPlan = addRoomTo(vPlan, name: 'Cuisine', floor: 0, width: 3000, depth: 4000).$1;

  return vPlan;
}

void main() {
  test('une scène se range normalisée : nom nettoyé, consigne au demi-degré dans les bornes', () {
    final vScene = const PlanScene(name: '  Confort ', on: true, setpoint: 21.3).normalized()!;

    expect(vScene.name, 'Confort');
    expect(vScene.setpoint, 21.5);
    expect(const PlanScene(name: 'A', on: true, setpoint: 50).normalized()!.setpoint, 32);
    expect(const PlanScene(name: 'A', on: true, setpoint: 2).normalized()!.setpoint, 10);
    expect(const PlanScene(name: 'Nuit', on: false, setpoint: 20).normalized()!.setpoint, isNull);
    expect(const PlanScene(name: '   ', on: true).normalized(), isNull);
  });

  test('une scène du même nom, à la casse près, est remplacée au lieu de s\'ajouter', () {
    var vPlan = _plan();
    vPlan = saveSceneIn(vPlan, 'Salon', const PlanScene(name: 'Confort', on: true, setpoint: 21));
    vPlan = saveSceneIn(vPlan, 'Salon', const PlanScene(name: 'confort', on: true, setpoint: 23));

    final vScenes = vPlan.roomNamed('Salon')!.scenes;
    expect(vScenes, hasLength(1));
    expect(vScenes.single.name, 'confort');
    expect(vScenes.single.setpoint, 23);
    expect(vPlan.roomNamed('Cuisine')!.scenes, isEmpty);
  });

  test('une pièce garde au plus six scènes, une pièce inconnue ou un nom vide ne change rien', () {
    var vPlan = _plan();
    for (var vIndex = 0; vIndex < maxScenesPerRoom + 2; vIndex++) {
      vPlan = saveSceneIn(vPlan, 'Salon', PlanScene(name: 'S$vIndex', on: false));
    }

    expect(vPlan.roomNamed('Salon')!.scenes, hasLength(maxScenesPerRoom));
    expect(saveSceneIn(vPlan, 'Cave', const PlanScene(name: 'X', on: false)), same(vPlan));
    expect(saveSceneIn(vPlan, 'Cuisine', const PlanScene(name: ' ', on: false)), same(vPlan));
  });

  test('une scène se retire par son nom', () {
    var vPlan = saveSceneIn(_plan(), 'Salon', const PlanScene(name: 'Nuit', on: false));
    vPlan = saveSceneIn(vPlan, 'Salon', const PlanScene(name: 'Confort', on: true, setpoint: 21));
    vPlan = removeSceneFrom(vPlan, 'Salon', 'Nuit');

    expect(vPlan.roomNamed('Salon')!.scenes.map((pScene) => pScene.name), ['Confort']);
    expect(removeSceneFrom(vPlan, 'Cave', 'Nuit'), same(vPlan));
  });

  test('les scènes survivent à l\'enregistrement, au renommage et au déplacement de la pièce', () {
    var vPlan = saveSceneIn(
      _plan(),
      'Salon',
      const PlanScene(name: 'Confort', on: true, setpoint: 21.5),
    );
    vPlan = renameRoomIn(vPlan, 'Salon', 'Séjour').$1;
    vPlan = moveRoomIn(vPlan, 'Séjour', 500, 500).$1;

    final vBack = parseHousePlan(housePlanJson(vPlan));

    final vScene = vBack.roomNamed('Séjour')!.scenes.single;
    expect(vScene.name, 'Confort');
    expect(vScene.on, isTrue);
    expect(vScene.setpoint, 21.5);
  });

  test('un fichier sans scènes ou aux scènes abîmées se relit sans elles', () {
    expect(parseScenes(null), isEmpty);
    expect(parseScenes('x'), isEmpty);
    final vScenes = parseScenes([
      {'name': 'Bon', 'on': true, 'setpoint': 22},
      {'name': 'bon', 'on': false},
      {'name': '', 'on': true},
      {'name': 'Sans état'},
      3,
    ]);

    expect(vScenes.map((pScene) => pScene.name), ['Bon']);
    expect(vScenes.single.setpoint, 22);
  });

  test('l\'heure fixe d\'une scène reste dans la journée et survit à l\'enregistrement', () {
    expect(const PlanScene(name: 'Matin', on: true, at: 390).atLabel, '06:30');
    expect(const PlanScene(name: 'Matin', on: true).atLabel, isNull);
    expect(const PlanScene(name: 'A', on: true, at: 5000).normalized()!.at, 1439);
    expect(const PlanScene(name: 'A', on: true, at: -5).normalized()!.at, 0);

    final vBack = parseScenes(scenesJson(const [PlanScene(name: 'Matin', on: true, at: 390)]));

    expect(vBack.single.at, 390);
    expect(parseScenes(scenesJson(const [PlanScene(name: 'Soir', on: true)])).single.at, isNull);
  });
}
