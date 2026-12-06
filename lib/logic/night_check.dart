/// Vérification avant la nuit : la porte de garage et les Velux sont-ils fermés ? Home ne le sait
/// que par estimation (voir `relay_state.dart`) : il signale ce qui est ouvert ou incertain, il
/// ne ferme rien tout seul.
library;

import 'relay.dart';
import 'relay_state.dart';

enum OpeningState { closed, open, unsure }

class OpeningStatus {
  const OpeningStatus({required this.name, required this.kind, required this.state});

  /// L'ouverture : son nom donné aux boutons, sinon le nom du premier bouton.
  final String name;
  final RelayKind kind;
  final OpeningState state;
}

/// État de chaque ouverture (porte de garage, Velux), un seul par ouverture même si plusieurs
/// boutons la commandent. Fermée seulement quand la position fermée n'est pas douteuse ; ouverte
/// dès qu'elle est estimée ouverte ; incertaine sinon, y compris en mouvement.
List<OpeningStatus> openingStatuses(
  List<RelayButton> pButtons,
  RelayEstimate Function(RelayButton) pEstimate,
) {
  final rStatuses = <OpeningStatus>[];
  final vSeen = <String>{};
  for (final vButton in pButtons) {
    if (vButton.kind == RelayKind.other || !vSeen.add(vButton.stateKey)) {
      continue;
    }
    final vEstimate = pEstimate(vButton);
    final vState = switch (vEstimate.position) {
      RelayPosition.open => OpeningState.open,
      RelayPosition.closed
          when !vEstimate.moving && vEstimate.confidence != RelayConfidence.doubtful =>
        OpeningState.closed,
      _ => OpeningState.unsure,
    };
    final vTarget = vButton.target?.trim() ?? '';
    rStatuses.add(
      OpeningStatus(
        name: vTarget.isEmpty ? vButton.name : vTarget,
        kind: vButton.kind,
        state: vState,
      ),
    );
  }

  return rStatuses;
}

/// Ouvertures à regarder avant de dormir : tout ce qui n'est pas sûrement fermé.
List<OpeningStatus> toCheckBeforeNight(List<OpeningStatus> pStatuses) => [
  for (final vStatus in pStatuses)
    if (vStatus.state != OpeningState.closed) vStatus,
];
