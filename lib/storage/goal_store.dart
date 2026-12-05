import 'dart:io';

import '../logic/ready_goal.dart';

/// Où vivent les objectifs de pièce : `objectifs-pieces.json` sur le téléphone, la mémoire dans les
/// tests.
abstract class GoalStore {
  Future<List<ReadyGoal>> load();

  Future<void> save(List<ReadyGoal> pGoals);
}

class MemoryGoalStore implements GoalStore {
  MemoryGoalStore([this.saved = const []]);

  List<ReadyGoal> saved;

  @override
  Future<List<ReadyGoal>> load() async => saved;

  @override
  Future<void> save(List<ReadyGoal> pGoals) async => saved = pGoals;
}

class FileGoalStore implements GoalStore {
  FileGoalStore(this.directory);

  final Directory directory;

  File get _file => File('${directory.path}/objectifs-pieces.json');

  @override
  Future<List<ReadyGoal>> load() async =>
      await _file.exists() ? parseGoals(await _file.readAsString()) : [];

  @override
  Future<void> save(List<ReadyGoal> pGoals) async {
    final vTemp = File('${_file.path}.tmp');
    await vTemp.writeAsString(goalsToJson(pGoals), flush: true);
    await vTemp.rename(_file.path);
  }
}
