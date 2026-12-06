import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/relay.dart';
import 'package:home/logic/relay_away.dart';
import 'package:home/logic/relay_state.dart';

void main() {
  RelayEstimate estimate(
    RelayPosition pPosition, [
    RelayConfidence pConfidence = RelayConfidence.confirmed,
  ]) => RelayEstimate(position: pPosition, confidence: pConfidence, moving: false);

  RelayButton velux({
    RelayAwayPolicy pPolicy = RelayAwayPolicy.close,
    RelayAction pAction = RelayAction.toggle,
    String pName = 'Velux',
    String? pTarget,
  }) => RelayButton(
    name: pName,
    host: '192.168.1.41',
    kind: RelayKind.velux,
    action: pAction,
    awayPolicy: pPolicy,
    target: pTarget,
  );

  List<RelayAwayTask> tasks(
    List<RelayButton> pButtons,
    RelayEstimate Function(RelayButton) pEstimate, {
    bool pAway = true,
  }) => relayAwayTasks(pButtons: pButtons, pEstimate: pEstimate, pAway: pAway);

  test('sans absence, rien à faire', () {
    expect(tasks([velux()], (_) => estimate(RelayPosition.open), pAway: false), isEmpty);
  });

  test('par défaut un bouton ne fait rien, même ouvert pendant une absence', () {
    expect(
      tasks([velux(pPolicy: RelayAwayPolicy.leave)], (_) => estimate(RelayPosition.open)),
      isEmpty,
    );
  });

  test('un Velux ouvert dont on veut la fermeture est fermé', () {
    final vTasks = tasks([velux()], (_) => estimate(RelayPosition.open));

    expect(vTasks.single.step, RelayAwayStep.close);
  });

  test('fermé ou inconnu : rien', () {
    expect(tasks([velux()], (_) => estimate(RelayPosition.closed)), isEmpty);
    expect(tasks([velux()], (_) => const RelayEstimate.unknown()), isEmpty);
  });

  test('une position douteuse ne ferme jamais : elle prévient', () {
    final vTasks = tasks([
      velux(),
    ], (_) => estimate(RelayPosition.open, RelayConfidence.doubtful));

    expect(vTasks.single.step, RelayAwayStep.notify);
  });

  test('la porte de garage ne se ferme jamais seule, elle prévient', () {
    const vGarage = RelayButton(
      name: 'Garage',
      host: '192.168.1.40',
      kind: RelayKind.garage,
      awayPolicy: RelayAwayPolicy.close,
    );

    expect(tasks([vGarage], (_) => estimate(RelayPosition.open)).single.step, RelayAwayStep.notify);
  });

  test('un bouton qui ouvre ou arrête ne peut pas fermer : il prévient', () {
    for (final vAction in [RelayAction.open, RelayAction.stop]) {
      final vTasks = tasks([velux(pAction: vAction)], (_) => estimate(RelayPosition.open));

      expect(vTasks.single.step, RelayAwayStep.notify, reason: vAction.name);
    }
  });

  test('le choix « prévenir » prévient sans fermer', () {
    final vTasks = tasks([
      velux(pPolicy: RelayAwayPolicy.notify),
    ], (_) => estimate(RelayPosition.open));

    expect(vTasks.single.step, RelayAwayStep.notify);
  });

  test('deux boutons d\'une même ouverture font une seule tâche, celle qui ferme', () {
    final vTasks = tasks([
      velux(pName: 'Monter', pAction: RelayAction.open, pTarget: 'salon'),
      velux(pName: 'Descendre', pAction: RelayAction.close, pTarget: 'salon'),
    ], (_) => estimate(RelayPosition.open));

    expect(vTasks, hasLength(1));
    expect(vTasks.single.button.name, 'Descendre');
    expect(vTasks.single.step, RelayAwayStep.close);
  });
}
