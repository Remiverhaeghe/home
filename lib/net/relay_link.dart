import 'dart:async';
import 'dart:io';

import '../logic/host_mask.dart';
import '../logic/relay.dart';
import '../storage/detail_log.dart';
import '../storage/response_log.dart';
import 'local_network.dart';

/// Le relais n'a pas pris l'ordre.
class RelayException implements Exception {
  const RelayException(this.message);

  final String message;

  @override
  String toString() => 'RelayException: $message';
}

/// Liaison avec les relais ; remplacée par une fausse dans les tests.
abstract interface class RelayLink {
  /// Envoie l'impulsion du bouton.
  Future<void> pulse(RelayButton pButton);
}

/// HTTP sur le réseau local : l'adresse est vérifiée avant chaque envoi.
class HttpRelayLink implements RelayLink {
  HttpRelayLink({this.detail, this.responses});

  /// Journal détaillé : chaque impulsion et son résultat.
  final DetailLog? detail;

  /// Temps de réponse de chaque impulsion, pour repérer un Wi-Fi faible.
  final ResponseLog? responses;

  static const _timeout = Duration(seconds: 4);

  Future<void> _seen(String pHost, int? pMilliseconds) async {
    try {
      await responses?.record(pHost, pMilliseconds);
    } on Object {
      // Le temps de réponse ne doit jamais empêcher une requête
    }
  }

  Future<void> _note(String pMessage) async {
    try {
      await detail?.note('relais', pMessage);
    } on Object {
      // Le journal ne doit jamais empêcher une commande
    }
  }

  @override
  Future<void> pulse(RelayButton pButton) async {
    final Uri vUri;
    try {
      vUri = relayRequest(pButton);
    } on FormatException {
      throw const RelayException('adresse hors du réseau de la maison');
    }
    final vWatch = Stopwatch()..start();
    final vTag = '« ${pButton.name} » ${maskHost(pButton.host)} sortie ${pButton.channel}';
    final vAccess = await requestLocalNetwork();
    final vClient = HttpClient()..connectionTimeout = _timeout;
    try {
      final vRequest = await vClient.getUrl(vUri).timeout(_timeout);
      final vResponse = await vRequest.close().timeout(_timeout);
      await vResponse.drain<void>().timeout(_timeout);
      if (vResponse.statusCode != 200) {
        throw RelayException('code ${vResponse.statusCode}');
      }
      await _note(
        'impulsion $vTag : faite en ${vWatch.elapsedMilliseconds} ms (réseau local : $vAccess)',
      );
      await _seen(maskHost(pButton.host), vWatch.elapsedMilliseconds);
    } on SocketException catch (pError) {
      final vReason = socketProblem(pError);
      await _note('impulsion $vTag : $vReason (réseau local : $vAccess)');
      await _seen(maskHost(pButton.host), null);
      throw RelayException(vReason);
    } on TimeoutException {
      await _note(
        'impulsion $vTag : pas de réponse en ${_timeout.inSeconds} s (réseau local : $vAccess)',
      );
      await _seen(maskHost(pButton.host), null);
      throw const RelayException('injoignable (délai dépassé)');
    } on RelayException catch (pError) {
      await _note('impulsion $vTag : ${pError.message}');
      await _seen(maskHost(pButton.host), null);
      rethrow;
    } finally {
      vClient.close(force: true);
    }
  }
}
