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

/// Chevauchement de chaque reprise avec la précédente, pour un relevé rangé pendant la demande.
const gatewayOverlap = Duration(minutes: 10);

class Gateway {
  const Gateway({this.host = '', this.port = defaultGatewayPort, this.token = '', this.lastSync});

  final String host;
  final int port;
  final String token;

  /// Dernière reprise réussie ; null avant la première.
  final DateTime? lastSync;

  /// Prête à servir : une adresse du réseau de la maison, un port valide et un jeton.
  bool get isValid =>
      isPrivateAddress(host.trim()) && port >= 1024 && port <= 65535 && token.trim().length >= 8;

  Gateway copyWith({String? host, int? port, String? token, DateTime? lastSync}) => Gateway(
    host: host ?? this.host,
    port: port ?? this.port,
    token: token ?? this.token,
    lastSync: lastSync ?? this.lastSync,
  );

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

    return Gateway(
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
