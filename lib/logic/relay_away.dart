/// Ouvertures à traiter pendant une absence : un Velux resté ouvert se ferme ou se signale, selon le
/// choix de l'utilisateur pour chaque bouton. Rien ne bouge sans ce choix.
library;

import 'relay.dart';
import 'relay_state.dart';

/// Ce qu'il faut faire d'une ouverture.
enum RelayAwayStep { close, notify }

class RelayAwayTask {
  const RelayAwayTask(this.button, this.step);

  final RelayButton button;
  final RelayAwayStep step;
}

/// Une ouverture se ferme seule si l'utilisateur l'a demandé, si ce n'est pas la porte de garage
/// (qui exige une confirmation à chaque commande) et si l'appui ferme : un bouton « fermer » ou une
/// bascule. Un bouton « ouvrir » ou « arrêter » ne ferme rien.
bool relayCanCloseAlone(RelayButton pButton) =>
    pButton.kind != RelayKind.garage &&
    (pButton.action == RelayAction.close || pButton.action == RelayAction.toggle);

/// Tâches d'une absence, une par ouverture (les boutons qui partagent une ouverture comptent pour
/// une). Sans absence, ou avec une position fermée ou inconnue, rien. Une position douteuse ne
/// ferme jamais : une bascule enverrait peut-être l'ordre inverse, la tâche devient un avertissement.
/// Pour une ouverture à plusieurs boutons, celui qui ferme est préféré.
List<RelayAwayTask> relayAwayTasks({
  required List<RelayButton> pButtons,
  required RelayEstimate Function(RelayButton pButton) pEstimate,
  required bool pAway,
}) {
  if (!pAway) {
    return const [];
  }
  final vByOpening = <String, RelayAwayTask>{};
  for (final vButton in pButtons) {
    if (vButton.awayPolicy == RelayAwayPolicy.leave) {
      continue;
    }
    final vEstimate = pEstimate(vButton);
    if (vEstimate.position != RelayPosition.open) {
      continue;
    }
    final vClose =
        vButton.awayPolicy == RelayAwayPolicy.close &&
        relayCanCloseAlone(vButton) &&
        vEstimate.confidence != RelayConfidence.doubtful &&
        !vEstimate.moving;
    final vTask = RelayAwayTask(vButton, vClose ? RelayAwayStep.close : RelayAwayStep.notify);
    final vCurrent = vByOpening[vButton.stateKey];
    if (vCurrent == null ||
        (vCurrent.step == RelayAwayStep.notify && vTask.step == RelayAwayStep.close)) {
      vByOpening[vButton.stateKey] = vTask;
    }
  }

  return vByOpening.values.toList();
}
