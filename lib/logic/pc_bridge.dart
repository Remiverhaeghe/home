/// Pont vers un ordinateur du réseau de la maison : l'adresse, le port et le jeton du petit
/// récepteur (`tool/recevoir_diagnostic.py`) auquel Home dépose le rapport de problème.
library;

import 'dart:convert';

import 'daikin.dart';

/// Port que le récepteur écoute par défaut.
const defaultBridgePort = 8765;

/// Taille maximale d'un fichier déposé (une sauvegarde avec des mois de relevés pèse plusieurs Mo) ;
/// le récepteur la refuse aussi.
const maxBridgeBytes = 25 * 1024 * 1024;

class PcBridge {
  const PcBridge({
    this.host = '',
    this.port = defaultBridgePort,
    this.token = '',
    this.nightly = false,
  });

  final String host;
  final int port;
  final String token;

  /// Envoi automatique de la sauvegarde et des journaux, une fois par nuit, en arrière-plan.
  final bool nightly;

  /// Prêt à servir : une adresse du réseau de la maison, un port valide et un jeton.
  bool get isValid =>
      isPrivateAddress(host.trim()) && port >= 1024 && port <= 65535 && token.trim().length >= 8;

  PcBridge copyWith({String? host, int? port, String? token, bool? nightly}) => PcBridge(
    host: host ?? this.host,
    port: port ?? this.port,
    token: token ?? this.token,
    nightly: nightly ?? this.nightly,
  );
}

String pcBridgeJson(PcBridge pBridge) => const JsonEncoder.withIndent('  ').convert({
  'version': 1,
  'host': pBridge.host,
  'port': pBridge.port,
  'token': pBridge.token,
  if (pBridge.nightly) 'nightly': true,
});

/// Relit le fichier ; un fichier abîmé redonne un pont vide.
PcBridge parsePcBridge(String pText) {
  try {
    final vDecoded = jsonDecode(pText);
    if (vDecoded is! Map<String, Object?>) {
      return const PcBridge();
    }
    final vHost = vDecoded['host'];
    final vPort = vDecoded['port'];
    final vToken = vDecoded['token'];

    return PcBridge(
      host: vHost is String ? vHost : '',
      port: vPort is int ? vPort : defaultBridgePort,
      token: vToken is String ? vToken : '',
      nightly: vDecoded['nightly'] == true,
    );
  } on FormatException {
    return const PcBridge();
  }
}

/// Nom du fichier déposé : `home-rapport-aaaammjj-hhmmss.txt`, jamais deux fois le même.
String bridgeFileName(DateTime pAt) {
  String two(int pValue) => pValue.toString().padLeft(2, '0');

  return 'home-rapport-${pAt.year}${two(pAt.month)}${two(pAt.day)}-'
      '${two(pAt.hour)}${two(pAt.minute)}${two(pAt.second)}.txt';
}

/// Heure de l'envoi de nuit : une fois par jour, à partir de 3 h, quand le téléphone est tranquille.
const nightlyHour = 3;

/// Faut-il envoyer maintenant ? Oui à partir de [nightlyHour] si rien n'est parti ce jour-là.
bool nightlyDue(DateTime pNow, DateTime? pLastSent) =>
    pNow.hour >= nightlyHour &&
    (pLastSent == null ||
        DateTime(
          pLastSent.year,
          pLastSent.month,
          pLastSent.day,
        ).isBefore(DateTime(pNow.year, pNow.month, pNow.day)));
