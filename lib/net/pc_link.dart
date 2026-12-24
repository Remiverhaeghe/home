import 'dart:async';
import 'dart:io';

import '../logic/host_mask.dart';
import '../logic/pc_bridge.dart';
import '../storage/detail_log.dart';
import 'local_network.dart';

/// Pourquoi un dépôt a échoué, dans une phrase que l'on peut afficher.
class PcLinkException implements Exception {
  const PcLinkException(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

/// Dépôt d'un fichier sur l'ordinateur de la maison ; remplacé par une fausse dans les tests.
abstract interface class PcLink {
  Future<void> send(PcBridge pBridge, String pFileName, List<int> pBytes, {String pApp = 'home'});
}

/// HTTP sur le réseau de la maison, jamais ailleurs : l'adresse est vérifiée avant chaque envoi.
/// Le jeton part dans l'en-tête et n'est jamais noté dans le journal.
class HttpPcLink implements PcLink {
  HttpPcLink({this.detail});

  final DetailLog? detail;

  static const _timeout = Duration(seconds: 8);

  @override
  Future<void> send(
    PcBridge pBridge,
    String pFileName,
    List<int> pBytes, {
    String pApp = 'home',
  }) async {
    if (!pBridge.isValid) {
      throw const PcLinkException('adresse, port ou jeton non valide');
    }
    if (pBytes.length > maxBridgeBytes) {
      throw const PcLinkException('fichier trop gros');
    }
    final vTag = 'pont PC ${maskHost(pBridge.host.trim())}';
    await requestLocalNetwork();
    final vClient = HttpClient()..connectionTimeout = _timeout;
    try {
      final vUri = Uri(
        scheme: 'http',
        host: pBridge.host.trim(),
        port: pBridge.port,
        path: '/depot',
        queryParameters: {'appli': pApp, 'nom': pFileName},
      );
      final vRequest = await vClient.postUrl(vUri).timeout(_timeout);
      vRequest.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer ${pBridge.token.trim()}')
        ..contentType = ContentType('text', 'plain', charset: 'utf-8')
        ..contentLength = pBytes.length;
      vRequest.add(pBytes);
      final vResponse = await vRequest.close().timeout(_timeout);
      await vResponse.drain<void>();
      if (vResponse.statusCode == 401) {
        await _note('$vTag : jeton refusé');
        throw const PcLinkException('jeton refusé par le récepteur');
      }
      if (vResponse.statusCode != 200) {
        await _note('$vTag : réponse ${vResponse.statusCode}');
        throw PcLinkException('le récepteur a répondu ${vResponse.statusCode}');
      }
      await _note('$vTag : $pFileName déposé (${pBytes.length} octets)');
    } on SocketException catch (pError) {
      await _note('$vTag : ${socketProblem(pError)}');
      throw PcLinkException(socketProblem(pError));
    } on IOException catch (pError) {
      // Connexion coupée en route (HttpException), échange TLS refusé… : tout ce qui n'est pas
      // une panne de socket mais empêche aussi le dépôt.
      await _note('$vTag : échange interrompu (${pError.runtimeType})');
      throw const PcLinkException('échange interrompu avec le récepteur');
    } on TimeoutException {
      await _note('$vTag : pas de réponse en ${_timeout.inSeconds} s');
      throw const PcLinkException('pas de réponse (le récepteur tourne-t-il ?)');
    } finally {
      vClient.close(force: true);
    }
  }

  Future<void> _note(String pLine) async {
    try {
      await detail?.note('pont', pLine);
    } on Object {
      // Le journal ne doit jamais faire échouer un dépôt.
    }
  }
}
