import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../logic/onecta.dart';
import '../logic/onecta_account.dart';
import '../storage/detail_log.dart';

/// Échec d'un échange avec Onecta : la raison est en français et ne contient jamais de secret.
class OnectaException implements Exception {
  const OnectaException(this.reason, {this.unauthorized = false, this.rateLimited = false});

  final String reason;

  /// Jeton refusé : il faut renouveler la connexion.
  final bool unauthorized;

  /// Limite de requêtes du jour atteinte.
  final bool rateLimited;

  @override
  String toString() => reason;
}

/// Liaison avec le cloud Daikin Onecta ; remplacée par une fausse dans les tests.
abstract interface class OnectaLink {
  /// Échange le code de connexion contre les jetons.
  Future<OnectaTokens> exchangeCode(OnectaCredentials pCredentials, String pCode);

  /// Renouvelle le jeton d'accès.
  Future<OnectaTokens> refresh(OnectaCredentials pCredentials, String pRefreshToken);

  Future<List<OnectaClim>> devices(String pAccessToken);

  Future<void> send(String pAccessToken, OnectaClim pClim, OnectaCommand pCommand);
}

/// HTTPS vers les deux serveurs de Daikin Europe et nulle part ailleurs. Le secret ne sert qu'à
/// l'échange et au renouvellement des jetons ; aucun jeton ni secret n'entre dans le journal.
class HttpOnectaLink implements OnectaLink {
  HttpOnectaLink({this.detail, DateTime Function()? pNow}) : _now = pNow ?? DateTime.now;

  final DetailLog? detail;
  final DateTime Function() _now;

  static const _timeout = Duration(seconds: 15);

  /// Un seul client gardé entre les appels : la connexion sécurisée reste ouverte une minute, ce qui
  /// évite une poignée de main TLS (une à deux secondes sur le réseau mobile) à chaque commande.
  HttpClient? _shared;

  HttpClient _client() => _shared ??= HttpClient()
    ..connectionTimeout = _timeout
    ..idleTimeout = const Duration(seconds: 60);

  /// Repart d'une connexion neuve après une panne, pour ne pas réutiliser une connexion morte.
  void _dropClient() {
    _shared?.close(force: true);
    _shared = null;
  }

  Future<OnectaTokens> _token(Map<String, String> pForm, {String? pPreviousRefresh}) async {
    final vBody = await _call(
      'POST',
      Uri.parse(onectaTokenUrl),
      pBody: pForm.entries
          .map(
            (pEntry) =>
                '${Uri.encodeQueryComponent(pEntry.key)}='
                '${Uri.encodeQueryComponent(pEntry.value)}',
          )
          .join('&'),
      pContentType: 'application/x-www-form-urlencoded',
      pTopic: 'jeton',
    );
    final vTokens = parseOnectaTokens(vBody, _now(), pPreviousRefresh: pPreviousRefresh);
    if (vTokens == null) {
      throw const OnectaException('réponse de connexion illisible');
    }

    return vTokens;
  }

  @override
  Future<OnectaTokens> exchangeCode(OnectaCredentials pCredentials, String pCode) => _token({
    'grant_type': 'authorization_code',
    'code': pCode,
    'redirect_uri': onectaRedirect,
    'client_id': pCredentials.clientId,
    'client_secret': pCredentials.clientSecret,
  });

  @override
  Future<OnectaTokens> refresh(OnectaCredentials pCredentials, String pRefreshToken) => _token({
    'grant_type': 'refresh_token',
    'refresh_token': pRefreshToken,
    'client_id': pCredentials.clientId,
    'client_secret': pCredentials.clientSecret,
  }, pPreviousRefresh: pRefreshToken);

  @override
  Future<List<OnectaClim>> devices(String pAccessToken) async => parseOnectaDevices(
    await _call(
      'GET',
      Uri.parse('$onectaApiBase/gateway-devices'),
      pToken: pAccessToken,
      pTopic: 'lecture',
    ),
  );

  @override
  Future<void> send(String pAccessToken, OnectaClim pClim, OnectaCommand pCommand) async {
    await _call(
      'PATCH',
      Uri.parse('$onectaApiBase${onectaCommandPath(pClim, pCommand)}'),
      pToken: pAccessToken,
      pBody: jsonEncode(pCommand.body),
      pContentType: 'application/json',
      pTopic: 'commande ${pCommand.characteristic}',
    );
  }

  /// Un appel avec un second essai quand Daikin a fermé la connexion gardée ouverte avant de
  /// répondre (« Connection closed before full header was received ») : la commande n'a pas été
  /// reçue, et la reprendre sur une connexion neuve ne la joue pas deux fois.
  Future<String> _call(
    String pMethod,
    Uri pUri, {
    required String pTopic,
    String? pToken,
    String? pBody,
    String? pContentType,
  }) async {
    try {
      return await _once(
        pMethod,
        pUri,
        pTopic: pTopic,
        pToken: pToken,
        pBody: pBody,
        pContentType: pContentType,
      );
    } on HttpException {
      _dropClient();
      await detail?.note('onecta', '$pTopic : connexion fermée par Daikin, nouvel essai');
    }
    try {
      return await _once(
        pMethod,
        pUri,
        pTopic: pTopic,
        pToken: pToken,
        pBody: pBody,
        pContentType: pContentType,
      );
    } on HttpException {
      _dropClient();
      await detail?.note('onecta', '$pTopic : connexion fermée par Daikin, abandon');
      throw const OnectaException('Daikin a coupé la connexion');
    }
  }

  Future<String> _once(
    String pMethod,
    Uri pUri, {
    required String pTopic,
    String? pToken,
    String? pBody,
    String? pContentType,
  }) async {
    if (!isOnectaUri(pUri)) {
      throw const OnectaException('adresse refusée : ce n\'est pas un serveur Onecta');
    }
    final vWatch = Stopwatch()..start();
    final vClient = _client();
    try {
      final vRequest = await vClient.openUrl(pMethod, pUri).timeout(_timeout);
      if (pToken != null) {
        vRequest.headers.set(HttpHeaders.authorizationHeader, 'Bearer $pToken');
      }
      if (pContentType != null) {
        vRequest.headers.set(HttpHeaders.contentTypeHeader, pContentType);
      }
      if (pBody != null) {
        vRequest.write(pBody);
      }
      final vResponse = await vRequest.close().timeout(_timeout);
      final vText = await vResponse.transform(utf8.decoder).join().timeout(_timeout);
      final vCode = vResponse.statusCode;
      await detail?.note('onecta', '$pTopic : code $vCode en ${vWatch.elapsedMilliseconds} ms');
      if (vCode == 429) {
        throw const OnectaException('limite de requêtes du jour atteinte', rateLimited: true);
      }
      if (vCode == 401 || vCode == 403) {
        throw OnectaException(
          vCode == 401 ? 'connexion expirée ou refusée' : 'accès refusé par Daikin',
          unauthorized: true,
        );
      }
      if (vCode < 200 || vCode >= 300) {
        throw OnectaException('Daikin a répondu avec le code $vCode');
      }

      return vText;
    } on SocketException catch (pError) {
      _dropClient();
      await detail?.note('onecta', '$pTopic : ${pError.osError?.message ?? 'réseau injoignable'}');
      throw const OnectaException('Daikin injoignable : réseau coupé ?');
    } on TimeoutException {
      _dropClient();
      await detail?.note('onecta', '$pTopic : pas de réponse en ${_timeout.inSeconds} s');
      throw const OnectaException('Daikin ne répond pas (délai dépassé)');
    } on HandshakeException {
      _dropClient();
      throw const OnectaException('connexion sécurisée refusée par Daikin');
    }
  }
}
