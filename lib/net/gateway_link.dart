import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../logic/gateway.dart';
import '../logic/host_mask.dart';
import '../storage/detail_log.dart';
import 'local_network.dart';

/// Pourquoi une reprise a échoué, dans une phrase que l'on peut afficher.
class GatewayLinkException implements Exception {
  const GatewayLinkException(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

/// Lecture de la passerelle de la maison ; remplacée par une fausse dans les tests.
abstract interface class GatewayLink {
  /// Corps JSON de `GET /releves?depuis=…`.
  Future<String> readings(Gateway pGateway, DateTime pSince);

  /// Corps JSON de `GET /etat` : capteurs entendus et dernier relevé de chacun.
  Future<String> status(Gateway pGateway);
}

/// HTTP sur le réseau de la maison, jamais ailleurs : l'adresse est vérifiée avant chaque demande.
/// Le jeton part dans l'en-tête et n'est jamais noté dans le journal.
class HttpGatewayLink implements GatewayLink {
  HttpGatewayLink({this.detail});

  final DetailLog? detail;

  static const _timeout = Duration(seconds: 10);

  /// Réponse la plus lourde acceptée (soixante jours de relevés de dix capteurs tiennent dedans).
  static const _maxBytes = 8 * 1024 * 1024;

  @override
  Future<String> readings(Gateway pGateway, DateTime pSince) =>
      _get(pGateway, '/releves', {'depuis': pSince.toIso8601String().split('.').first});

  @override
  Future<String> status(Gateway pGateway) => _get(pGateway, '/etat', const {});

  Future<String> _get(Gateway pGateway, String pPath, Map<String, String> pQuery) async {
    if (!pGateway.isValid) {
      throw const GatewayLinkException('adresse, port ou jeton non valide');
    }
    final vTag = 'passerelle ${maskHost(pGateway.host.trim())}';
    await requestLocalNetwork();
    final vClient = HttpClient()..connectionTimeout = _timeout;
    try {
      final vUri = Uri(
        scheme: 'http',
        host: pGateway.host.trim(),
        port: pGateway.port,
        path: pPath,
        queryParameters: pQuery.isEmpty ? null : pQuery,
      );
      final vRequest = await vClient.getUrl(vUri).timeout(_timeout);
      vRequest.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${pGateway.token.trim()}');
      final vResponse = await vRequest.close().timeout(_timeout);
      if (vResponse.statusCode == 401) {
        await vResponse.drain<void>();
        await _note('$vTag : jeton refusé');
        throw const GatewayLinkException('jeton refusé par la passerelle');
      }
      if (vResponse.statusCode != 200) {
        await vResponse.drain<void>();
        await _note('$vTag : réponse ${vResponse.statusCode}');
        throw GatewayLinkException('la passerelle a répondu ${vResponse.statusCode}');
      }
      final vBytes = <int>[];
      await for (final vChunk in vResponse.timeout(_timeout)) {
        vBytes.addAll(vChunk);
        if (vBytes.length > _maxBytes) {
          throw const GatewayLinkException('réponse trop lourde');
        }
      }

      return utf8.decode(vBytes, allowMalformed: true);
    } on SocketException catch (pError) {
      await _note('$vTag : ${socketProblem(pError)}');
      throw GatewayLinkException(socketProblem(pError));
    } on TimeoutException {
      await _note('$vTag : pas de réponse en ${_timeout.inSeconds} s');
      throw const GatewayLinkException('pas de réponse (la passerelle tourne-t-elle ?)');
    } finally {
      vClient.close(force: true);
    }
  }

  Future<void> _note(String pLine) async {
    try {
      await detail?.note('passerelle', pLine);
    } on Object {
      // Le journal ne doit jamais faire échouer une reprise.
    }
  }
}
