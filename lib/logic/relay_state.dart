/// Position estimée d'une porte de garage ou d'un Velux commandé par impulsion. Le relais ne dit
/// jamais où en est la porte : Home déduit sa position des ordres qu'il a envoyés depuis le
/// dernier moment où la position a été confirmée, et dit à quel point il est sûr.
library;

import 'dart:convert';

import 'relay.dart';

enum RelayPosition { open, closed, unknown }

/// Confiance de l'estimation. `confirmed` : rien n'a bougé depuis une confirmation. `estimated` :
/// la position se déduit de peu d'ordres. `doubtful` : trop d'ordres ou trop de temps, une
/// télécommande a pu agir sans que Home le sache.
enum RelayConfidence { confirmed, estimated, doubtful }

/// Un ordre envoyé par Home.
class RelayPress {
  const RelayPress({required this.action, required this.at});

  final RelayAction action;
  final DateTime at;
}

/// Position confirmée à la main (ou par un capteur plus tard).
class RelayConfirmation {
  const RelayConfirmation({required this.position, required this.at});

  final RelayPosition position;
  final DateTime at;
}

class RelayEstimate {
  const RelayEstimate({
    required this.position,
    required this.confidence,
    required this.moving,
    this.since,
  });

  /// Rien de connu : aucune confirmation, ou l'arrêt en route d'une porte.
  const RelayEstimate.unknown()
    : position = RelayPosition.unknown,
      confidence = RelayConfidence.doubtful,
      moving = false,
      since = null;

  final RelayPosition position;
  final RelayConfidence confidence;

  /// Vrai pendant la durée de course qui suit un ordre.
  final bool moving;

  /// Moment du dernier ordre ou de la dernière confirmation.
  final DateTime? since;
}

/// Durée de course d'une porte ou d'un Velux, le temps pendant lequel la position est « en
/// mouvement ». Valeurs prudentes, à ajuster avec les vraies durées.
Duration relayTravel(RelayKind pKind) => switch (pKind) {
  RelayKind.garage => const Duration(seconds: 25),
  RelayKind.velux => const Duration(seconds: 45),
  RelayKind.other => const Duration(seconds: 10),
};

/// Au-delà, une télécommande a très bien pu agir sans que Home le sache.
const relayStaleAfter = Duration(hours: 24);

/// Nombre d'ordres sans confirmation à partir duquel l'estimation devient douteuse.
const relayDoubtfulPresses = 3;

/// Ordres gardés par bouton.
const relayKeepPresses = 20;

/// Position estimée à l'instant [pNow] d'après [pPresses] (dans l'ordre) envoyés après la
/// confirmation [pConfirmed] ; les ordres plus anciens que la confirmation sont ignorés.
///
/// Règles : `open` et `close` fixent la position ; `stop` l'efface ; `toggle` l'inverse, sauf si
/// l'ordre précédent date de moins que [pTravel] (la porte est en route : l'appui l'arrête).
/// Sans confirmation, un ordre `open` ou `close` suffit à connaître la position, pas un `toggle`.
RelayEstimate estimateRelay({
  required List<RelayPress> pPresses,
  RelayConfirmation? pConfirmed,
  required DateTime pNow,
  required Duration pTravel,
}) {
  final vPresses = [
    for (final vPress in pPresses)
      if (pConfirmed == null || vPress.at.isAfter(pConfirmed.at)) vPress,
  ]..sort((pA, pB) => pA.at.compareTo(pB.at));
  var vPosition = pConfirmed?.position ?? RelayPosition.unknown;
  DateTime? vPrevious;
  for (final vPress in vPresses) {
    final vStopsMotion = vPrevious != null && vPress.at.difference(vPrevious) < pTravel;
    vPosition = switch (vPress.action) {
      RelayAction.open => RelayPosition.open,
      RelayAction.close => RelayPosition.closed,
      RelayAction.stop => RelayPosition.unknown,
      RelayAction.toggle =>
        vStopsMotion
            ? RelayPosition.unknown
            : switch (vPosition) {
                RelayPosition.open => RelayPosition.closed,
                RelayPosition.closed => RelayPosition.open,
                RelayPosition.unknown => RelayPosition.unknown,
              },
    };
    vPrevious = vPress.at;
  }
  final vSince = vPresses.isNotEmpty ? vPresses.last.at : pConfirmed?.at;
  if (vPosition == RelayPosition.unknown || vSince == null) {
    return RelayEstimate(
      position: RelayPosition.unknown,
      confidence: RelayConfidence.doubtful,
      moving: false,
      since: vSince,
    );
  }
  final vMoving = vPresses.isNotEmpty && pNow.difference(vPresses.last.at) < pTravel;
  final RelayConfidence vConfidence;
  final vFreshConfirmation =
      pConfirmed != null && pNow.difference(pConfirmed.at) <= relayStaleAfter;
  if (vFreshConfirmation && vPresses.isEmpty) {
    vConfidence = RelayConfidence.confirmed;
  } else if (vPresses.length >= relayDoubtfulPresses || pNow.difference(vSince) > relayStaleAfter) {
    vConfidence = RelayConfidence.doubtful;
  } else {
    vConfidence = RelayConfidence.estimated;
  }

  return RelayEstimate(
    position: vPosition,
    confidence: vConfidence,
    moving: vMoving,
    since: vSince,
  );
}

/// Ce que Home garde d'un bouton : sa dernière confirmation et ses derniers ordres.
class RelayHistory {
  const RelayHistory({this.confirmed, this.presses = const []});

  final RelayConfirmation? confirmed;
  final List<RelayPress> presses;

  RelayHistory withPress(RelayPress pPress) {
    final vAll = [...presses, pPress];

    return RelayHistory(
      confirmed: confirmed,
      presses: vAll.length > relayKeepPresses ? vAll.sublist(vAll.length - relayKeepPresses) : vAll,
    );
  }

  /// Une confirmation remplace tout : les ordres d'avant ne comptent plus.
  RelayHistory withConfirmation(RelayConfirmation pConfirmed) =>
      RelayHistory(confirmed: pConfirmed);
}

/// Version du fichier `relais-etat.json`.
const relayStateFileVersion = 1;

String relayStateJson(Map<String, RelayHistory> pHistories) =>
    const JsonEncoder.withIndent('  ').convert({
      'version': relayStateFileVersion,
      'buttons': {
        for (final vEntry in pHistories.entries)
          vEntry.key: {
            if (vEntry.value.confirmed != null)
              'confirmed': {
                'position': vEntry.value.confirmed!.position.name,
                'at': vEntry.value.confirmed!.at.toIso8601String(),
              },
            'presses': [
              for (final vPress in vEntry.value.presses)
                {'action': vPress.action.name, 'at': vPress.at.toIso8601String()},
            ],
          },
      },
    });

T? _enumByName<T extends Enum>(List<T> pValues, Object? pName) {
  for (final vValue in pValues) {
    if (vValue.name == pName) {
      return vValue;
    }
  }

  return null;
}

/// Relit le fichier. Un fichier abîmé, d'une autre version, ou une entrée illisible donne moins
/// d'historique, jamais une erreur : une position qu'on ne connaît plus est « inconnue ».
Map<String, RelayHistory> parseRelayState(String pJson) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pJson);
  } on FormatException {
    return {};
  }
  if (vRoot is! Map<String, dynamic> || vRoot['version'] != relayStateFileVersion) {
    return {};
  }
  final vButtons = vRoot['buttons'];
  if (vButtons is! Map<String, dynamic>) {
    return {};
  }
  final rResult = <String, RelayHistory>{};
  for (final vEntry in vButtons.entries) {
    final vValue = vEntry.value;
    if (vValue is! Map<String, dynamic>) {
      continue;
    }
    RelayConfirmation? vConfirmed;
    final vRawConfirmed = vValue['confirmed'];
    if (vRawConfirmed is Map<String, dynamic>) {
      final vPosition = _enumByName(RelayPosition.values, vRawConfirmed['position']);
      final vAtText = vRawConfirmed['at'];
      final vAt = vAtText is String ? DateTime.tryParse(vAtText) : null;
      if (vPosition != null && vAt != null) {
        vConfirmed = RelayConfirmation(position: vPosition, at: vAt);
      }
    }
    final vPresses = <RelayPress>[];
    final vRawPresses = vValue['presses'];
    if (vRawPresses is List) {
      for (final vRaw in vRawPresses) {
        if (vRaw is! Map<String, dynamic>) {
          continue;
        }
        final vAction = _enumByName(RelayAction.values, vRaw['action']);
        final vAtText = vRaw['at'];
        final vAt = vAtText is String ? DateTime.tryParse(vAtText) : null;
        if (vAction != null && vAt != null) {
          vPresses.add(RelayPress(action: vAction, at: vAt));
        }
      }
    }
    rResult[vEntry.key] = RelayHistory(confirmed: vConfirmed, presses: vPresses);
  }

  return rResult;
}
