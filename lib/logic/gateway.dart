/// Passerelle de la maison (`tool/uno_q/passerelle_capteurs.py`, voir `docs/passerelle-uno-q.md`) :
/// elle relève les capteurs en continu et l'appli reprend ses relevés sur le Wi-Fi pour combler les
/// trous laissés quand le téléphone est loin des capteurs.
library;

import 'dart:convert';

import 'daikin.dart';
import 'pending_readings.dart';
import 'reading.dart';

/// Port que la passerelle écoute par défaut.
const defaultGatewayPort = 8357;

/// Première reprise : une semaine au plus, la passerelle en garde soixante jours.
const gatewayFirstSpan = Duration(days: 7);

/// Un capteur est « entendu » quand son dernier relevé sur la passerelle date de moins de trois
/// heures (la passerelle fait un tour toutes les cinq minutes).
const gatewayQuietAfter = Duration(hours: 3);

/// Chevauchement de chaque reprise avec la précédente, pour un relevé rangé pendant la demande.
const gatewayOverlap = Duration(minutes: 10);

class Gateway {
  const Gateway({
    this.host = '',
    this.port = defaultGatewayPort,
    this.token = '',
    this.lastSync,
    this.state,
  });

  final String host;
  final int port;
  final String token;

  /// Dernière reprise réussie ; null avant la première.
  final DateTime? lastSync;

  /// Ce que la passerelle disait d'elle-même à la dernière reprise ; null avant la première ou
  /// quand elle n'a pas répondu à la question.
  final GatewayState? state;

  /// Prête à servir : une adresse du réseau de la maison, un port valide et un jeton.
  bool get isValid =>
      isPrivateAddress(host.trim()) && port >= 1024 && port <= 65535 && token.trim().length >= 8;

  Gateway copyWith({
    String? host,
    int? port,
    String? token,
    DateTime? lastSync,
    GatewayState? state,
  }) => Gateway(
    host: host ?? this.host,
    port: port ?? this.port,
    token: token ?? this.token,
    lastSync: lastSync ?? this.lastSync,
    state: state ?? this.state,
  );

  /// Vrai quand, à la dernière reprise, la passerelle n'avait entendu aucun capteur depuis trois
  /// heures : elle s'est tue (carte éteinte, Bluetooth bloqué, capteurs hors de portée).
  bool get isSilent => isValid && lastSync != null && (state?.isSilent ?? false);

  /// Début de la prochaine reprise.
  DateTime since(DateTime pNow) =>
      lastSync?.subtract(gatewayOverlap) ?? pNow.subtract(gatewayFirstSpan);
}

String gatewayJson(Gateway pGateway) => const JsonEncoder.withIndent('  ').convert({
  'version': 1,
  'host': pGateway.host,
  'port': pGateway.port,
  'token': pGateway.token,
  if (pGateway.lastSync case final vAt?) 'lastSync': vAt.toIso8601String(),
  if (pGateway.state case final GatewayState vState) ...{
    'heard': vState.heard,
    'total': vState.total,
    if (vState.newest case final vNewest?) 'newest': vNewest.toIso8601String(),
  },
});

/// Relit le fichier ; un fichier abîmé redonne une passerelle vide.
Gateway parseGateway(String pText) {
  try {
    final vDecoded = jsonDecode(pText);
    if (vDecoded is! Map<String, Object?>) {
      return const Gateway();
    }
    final vHost = vDecoded['host'];
    final vPort = vDecoded['port'];
    final vToken = vDecoded['token'];
    final vLast = vDecoded['lastSync'];
    final vHeard = vDecoded['heard'];
    final vTotal = vDecoded['total'];
    final vNewest = vDecoded['newest'];

    return Gateway(
      state: vHeard is int && vTotal is int
          ? GatewayState(
              heard: vHeard,
              total: vTotal,
              newest: vNewest is String ? DateTime.tryParse(vNewest) : null,
            )
          : null,
      host: vHost is String ? vHost : '',
      port: vPort is int ? vPort : defaultGatewayPort,
      token: vToken is String ? vToken : '',
      lastSync: vLast is String ? DateTime.tryParse(vLast) : null,
    );
  } on FormatException {
    return const Gateway();
  }
}

/// Relevés d'une réponse `/releves` de la passerelle, prêts à être rangés comme l'historique
/// rattrapé. Un relevé incomplet, hors des bornes du capteur (-40 à 80 °C, 0 à 100 %) ou d'un
/// capteur absent de [pKnown] est ignoré ; une réponse illisible n'en donne aucun.
List<PendingReading> parseGatewayReadings(String pText, Set<String> pKnown) {
  final Object? vDecoded;
  try {
    vDecoded = jsonDecode(pText);
  } on FormatException {
    return const [];
  }
  if (vDecoded is! Map<String, Object?> || vDecoded['readings'] is! List<Object?>) {
    return const [];
  }
  final vKnown = {for (final vName in pKnown) vName.trim().toLowerCase()};
  final rReadings = <PendingReading>[];
  for (final vItem in vDecoded['readings']! as List<Object?>) {
    if (vItem is! Map<String, Object?>) {
      continue;
    }
    final vSensor = vItem['sensor'];
    final vAt = vItem['at'];
    final vTemp = vItem['temp'];
    final vHumidity = vItem['humidity'];
    final vDate = vAt is String ? DateTime.tryParse(vAt) : null;
    if (vSensor is! String ||
        !vKnown.contains(vSensor.trim().toLowerCase()) ||
        vDate == null ||
        vTemp is! num ||
        vHumidity is! num ||
        vTemp < -40 ||
        vTemp > 80 ||
        vHumidity < 0 ||
        vHumidity > 100) {
      continue;
    }
    rReadings.add(
      PendingReading(
        sensor: vSensor.trim(),
        reading: Reading(at: vDate, temp: vTemp.toDouble(), humidity: vHumidity.toDouble()),
      ),
    );
  }

  return rReadings;
}

/// Ce que la passerelle dit d'elle-même (`GET /etat`) : combien de capteurs elle connaît, combien
/// elle a entendus récemment et la date du relevé le plus récent.
class GatewayState {
  const GatewayState({required this.heard, required this.total, this.newest});

  final int heard;
  final int total;
  final DateTime? newest;

  /// Aucun capteur entendu récemment, ou aucun capteur du tout.
  bool get isSilent => heard == 0;

  /// Certains capteurs seulement ont été entendus.
  bool get isPartial => heard > 0 && heard < total;
}

/// Réponse `/etat` lue à l'instant [pNow] : un capteur est entendu quand son dernier relevé date de
/// moins de [gatewayQuietAfter]. Null quand le texte n'est pas une réponse de la passerelle.
GatewayState? parseGatewayState(String pText, DateTime pNow) {
  final Object? vDecoded;
  try {
    vDecoded = jsonDecode(pText);
  } on FormatException {
    return null;
  }
  if (vDecoded is! Map<String, Object?> || vDecoded['capteurs'] is! List<Object?>) {
    return null;
  }
  var vTotal = 0;
  var vHeard = 0;
  DateTime? vNewest;
  for (final vItem in vDecoded['capteurs']! as List<Object?>) {
    if (vItem is! Map<String, Object?>) {
      continue;
    }
    vTotal++;
    final vLast = vItem['last'];
    final vAt = vLast is String ? DateTime.tryParse(vLast) : null;
    if (vAt == null) {
      continue;
    }
    if (vNewest == null || vAt.isAfter(vNewest)) {
      vNewest = vAt;
    }
    if (pNow.difference(vAt) < gatewayQuietAfter) {
      vHeard++;
    }
  }

  return GatewayState(heard: vHeard, total: vTotal, newest: vNewest);
}
