import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../logic/host_mask.dart';
import '../logic/pellet.dart';
import '../storage/detail_log.dart';
import '../storage/response_log.dart';
import 'local_network.dart';

class PelletException implements Exception {
  const PelletException(this.message);

  final String message;

  @override
  String toString() => 'PelletException: $message';
}

/// Liaison avec le poêle ; remplacée par une fausse dans les tests.
abstract interface class PelletLink {
  Future<PelletState> read(PelletStove pStove);

  Future<void> setPower(PelletStove pStove, {required bool pOn});

  Future<void> setTarget(PelletStove pStove, double pCelsius);
}

/// HTTPS sur le réseau local. Le poêle présente un certificat auto-signé : il n'est accepté que
/// pour l'adresse déjà vérifiée comme privée, jamais pour un autre serveur.
class HttpsPelletLink implements PelletLink {
  HttpsPelletLink({this.detail, this.responses});

  /// Journal détaillé : chaque requête, chaque échec et chaque changement d'étape du poêle.
  final DetailLog? detail;

  /// Temps de réponse de chaque requête, pour repérer un Wi-Fi faible.
  final ResponseLog? responses;

  static const _timeout = Duration(seconds: 5);

  /// Dernière étape vue par adresse, pour ne noter que les changements.
  static final _stages = <String, int?>{};

  Future<void> _seen(String pHost, int? pMilliseconds) async {
    try {
      await responses?.record(pHost, pMilliseconds);
    } on Object {
      // Le temps de réponse ne doit jamais empêcher une requête
    }
  }

  Future<void> _note(String pMessage) async {
    try {
      await detail?.note('poele', pMessage);
    } on Object {
      // Le journal ne doit jamais empêcher de parler au poêle
    }
  }

  Future<String> _post(PelletStove pStove, String pBody) async {
    final Uri vUri;
    try {
      vUri = pelletUri(pStove);
    } on FormatException {
      throw const PelletException('adresse hors du réseau de la maison');
    }
    final vWatch = Stopwatch()..start();
    final vTag = '${maskHost(pStove.host)} ${pBody.split('&').first}';
    final vAccess = await requestLocalNetwork();
    final vClient = HttpClient()
      ..connectionTimeout = _timeout
      ..badCertificateCallback = (pCert, pHost, pPort) => pHost == pStove.host;
    try {
      final vRequest = await vClient.postUrl(vUri).timeout(_timeout);
      final vLogin = base64.encode(utf8.encode('${pStove.serial}:${pStove.password}'));
      vRequest.headers
        ..set(HttpHeaders.authorizationHeader, 'Basic $vLogin')
        ..contentType = ContentType.text;
      vRequest.write(pBody);
      final vResponse = await vRequest.close().timeout(_timeout);
      final vText = await vResponse.transform(utf8.decoder).join().timeout(_timeout);
      if (vResponse.statusCode == 401) {
        throw const PelletException('identifiants refusés');
      }
      if (vResponse.statusCode != 200) {
        throw PelletException('code ${vResponse.statusCode}');
      }

      await _note('$vTag : réponse en ${vWatch.elapsedMilliseconds} ms (réseau local : $vAccess)');
      await _seen(maskHost(pStove.host), vWatch.elapsedMilliseconds);

      return vText;
    } on SocketException catch (pError) {
      final vReason = socketProblem(pError);
      await _note('$vTag : $vReason (réseau local : $vAccess)');
      await _seen(maskHost(pStove.host), null);
      throw PelletException(vReason);
    } on HandshakeException {
      await _note('$vTag : échec de la connexion sécurisée (certificat du poêle)');
      await _seen(maskHost(pStove.host), null);
      throw const PelletException('injoignable (connexion sécurisée refusée)');
    } on TimeoutException {
      await _note('$vTag : pas de réponse en ${_timeout.inSeconds} s (réseau local : $vAccess)');
      await _seen(maskHost(pStove.host), null);
      throw const PelletException('injoignable (délai dépassé)');
    } on PelletException catch (pError) {
      await _note('$vTag : ${pError.message}');
      await _seen(maskHost(pStove.host), null);
      rethrow;
    } finally {
      vClient.close(force: true);
    }
  }

  @override
  Future<PelletState> read(PelletStove pStove) async {
    final vState = PelletState.parse(await _post(pStove, pelletReadBody));
    if (vState == null) {
      await _note('${maskHost(pStove.host)} : réponse incomplète, état illisible');
      throw const PelletException('réponse incomplète');
    }
    final vBefore = _stages[pStove.host];
    if (!_stages.containsKey(pStove.host) || vBefore != vState.code) {
      await _note(
        '${maskHost(pStove.host)} : étape ${vState.code} (« ${vState.phase.name} »)'
        '${_stages.containsKey(pStove.host) ? ', avant : $vBefore' : ''}',
      );
      _stages[pStove.host] = vState.code;
    }

    return vState;
  }

  @override
  Future<void> setPower(PelletStove pStove, {required bool pOn}) async {
    await _post(pStove, pelletPowerBody(pOn: pOn));
  }

  @override
  Future<void> setTarget(PelletStove pStove, double pCelsius) async {
    await _post(pStove, pelletTargetBody(pCelsius));
  }
}
