import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../logic/daikin.dart';
import '../logic/host_mask.dart';
import '../storage/detail_log.dart';
import '../storage/response_log.dart';
import 'local_network.dart';

/// Liaison avec les climatisations ; remplacée par une fausse dans les tests.
abstract interface class DaikinLink {
  Future<DaikinInfo> info(String pHost);

  Future<DaikinState> read(String pHost);

  Future<void> write(String pHost, DaikinControl pControl);

  /// Adresses des modules qui répondent sur le réseau de la maison.
  Stream<String> discover();
}

/// HTTP sur le réseau local, sans aucun envoi hors de la maison : les adresses sont vérifiées
/// avant chaque requête.
class HttpDaikinLink implements DaikinLink {
  HttpDaikinLink({this.detail, this.responses});

  /// Journal détaillé : chaque requête, chaque échec et chaque étape de la recherche y sont notés.
  final DetailLog? detail;

  /// Temps de réponse de chaque requête, pour repérer un Wi-Fi faible.
  final ResponseLog? responses;

  static const _timeout = Duration(seconds: 4);
  static const _discoveryPort = 30050;
  static const _discoveryWindow = Duration(seconds: 4);
  static const _sweepTimeout = Duration(milliseconds: 800);
  static const _sweepBatch = 48;

  Future<String> _get(String pHost, String pPath) async {
    if (!isPrivateAddress(pHost)) {
      throw const DaikinException('adresse hors du réseau de la maison');
    }
    final vWatch = Stopwatch()..start();
    final vTag = '${maskHost(pHost)} ${pPath.split('?').first}';
    final vAccess = await requestLocalNetwork();
    final vClient = HttpClient()..connectionTimeout = _timeout;
    try {
      final vRequest = await vClient.getUrl(Uri.parse('http://$pHost$pPath')).timeout(_timeout);
      final vResponse = await vRequest.close().timeout(_timeout);
      if (vResponse.statusCode != 200) {
        await _explainRefusal(pHost, vTag, vResponse);
        throw DaikinException(daikinCodeReason(vResponse.statusCode));
      }
      final vBody = await vResponse.transform(utf8.decoder).join().timeout(_timeout);
      await _note('$vTag : réponse en ${vWatch.elapsedMilliseconds} ms (réseau local : $vAccess)');
      await _seen(maskHost(pHost), vWatch.elapsedMilliseconds);

      return vBody;
    } on SocketException catch (pError) {
      final vReason = socketProblem(pError);
      await _note(
        '$vTag : $vReason après ${vWatch.elapsedMilliseconds} ms (réseau local : $vAccess)',
      );
      await _seen(maskHost(pHost), null);
      throw DaikinException(vReason);
    } on TimeoutException {
      await _note('$vTag : pas de réponse en ${_timeout.inSeconds} s (réseau local : $vAccess)');
      await _seen(maskHost(pHost), null);
      throw const DaikinException('injoignable (délai dépassé)');
    } on DaikinException catch (pError) {
      await _note('$vTag : ${pError.reason} après ${vWatch.elapsedMilliseconds} ms');
      await _seen(maskHost(pHost), null);
      rethrow;
    } finally {
      vClient.close(force: true);
    }
  }

  /// Note dans le journal ce que le module répond quand il refuse : de quoi savoir s'il veut une
  /// clé, parle HTTPS ou a l'API récente. Rien n'est envoyé ailleurs que vers le module.
  Future<void> _explainRefusal(String pHost, String pTag, HttpClientResponse pResponse) async {
    try {
      final vHeaders = <String, String>{};
      pResponse.headers.forEach((pName, pValues) => vHeaders[pName] = pValues.join(' '));
      final vBody = await pResponse
          .transform(utf8.decoder)
          .join()
          .timeout(_sweepTimeout, onTimeout: () => '');
      final vPorts = <int>[
        for (final vPort in const [80, 443])
          if (await _portOpen(pHost, vPort)) vPort,
      ];
      await _note('$pTag : ${await _probeMultireq(pHost)}');
      await _note(
        '$pTag : ${daikinRefusalNote(pResponse.statusCode, vHeaders, vBody, pOpenPorts: vPorts, pMultireqCode: await _statusOf(pHost, '/dsiot/multireq'))}',
      );
    } on Object {
      // Le diagnostic ne doit jamais changer le résultat de la requête
    }
  }

  /// Lecture d'essai de l'API récente, en lecture seule, vers le module seulement.
  Future<String> _probeMultireq(String pHost) async {
    final vClient = HttpClient()..connectionTimeout = _sweepTimeout;
    try {
      final vRequest = await vClient
          .postUrl(Uri.parse('http://$pHost/dsiot/multireq'))
          .timeout(_timeout);
      vRequest.headers.contentType = ContentType.json;
      vRequest.write(daikinMultireqProbe);
      final vResponse = await vRequest.close().timeout(_timeout);
      final vBody = await vResponse.transform(utf8.decoder).join().timeout(_timeout);

      return daikinMultireqNote(vResponse.statusCode, vBody);
    } on Object {
      return daikinMultireqNote(null, '');
    } finally {
      vClient.close(force: true);
    }
  }

  Future<bool> _portOpen(String pHost, int pPort) async {
    try {
      final vSocket = await Socket.connect(pHost, pPort, timeout: _sweepTimeout);
      vSocket.destroy();

      return true;
    } on Object {
      return false;
    }
  }

  Future<int?> _statusOf(String pHost, String pPath) async {
    final vClient = HttpClient()..connectionTimeout = _sweepTimeout;
    try {
      final vRequest = await vClient
          .getUrl(Uri.parse('http://$pHost$pPath'))
          .timeout(_sweepTimeout);
      final vResponse = await vRequest.close().timeout(_sweepTimeout);
      await vResponse.drain<void>().timeout(_sweepTimeout);

      return vResponse.statusCode;
    } on Object {
      return null;
    } finally {
      vClient.close(force: true);
    }
  }

  Future<void> _seen(String pHost, int? pMilliseconds) async {
    try {
      await responses?.record(pHost, pMilliseconds);
    } on Object {
      // Le temps de réponse ne doit jamais empêcher une requête
    }
  }

  Future<void> _note(String pMessage) async {
    try {
      await detail?.note('clim', pMessage);
    } on Object {
      // Le journal ne doit jamais empêcher de parler à une clim
    }
  }

  @override
  Future<DaikinInfo> info(String pHost) async =>
      DaikinInfo.parse(await _get(pHost, '/common/basic_info'));

  @override
  Future<DaikinState> read(String pHost) async {
    final vControl = DaikinControl.parse(await _get(pHost, '/aircon/get_control_info'));
    final vSensors = DaikinSensors.parse(await _get(pHost, '/aircon/get_sensor_info'));

    return DaikinState(control: vControl, sensors: vSensors);
  }

  @override
  Future<void> write(String pHost, DaikinControl pControl) async {
    parseDaikinReply(await _get(pHost, '/aircon/set_control_info?${pControl.toQuery()}'));
  }

  @override
  Stream<String> discover() async* {
    final vWatch = Stopwatch()..start();
    final vAccess = await requestLocalNetwork();
    final vLocals = await _localAddresses();
    await _note(
      'recherche : réseau local $vAccess, adresses du téléphone : '
      '${vLocals.isEmpty ? 'aucune' : vLocals.map(maskHost).join(', ')}',
    );
    final vSeen = <String>{...vLocals};
    // Diffusion UDP d'abord, puis balayage du réseau pour les box qui la bloquent
    var vFound = 0;
    await for (final vHost in _discoverUdp(vLocals, vSeen)) {
      vFound++;
      yield vHost;
    }
    await _note(
      'recherche : diffusion UDP terminée, $vFound module(s) en ${vWatch.elapsedMilliseconds} ms',
    );
    await for (final vHost in _discoverBySweep(vLocals, vSeen)) {
      vFound++;
      yield vHost;
    }
    await _note(
      'recherche terminée : $vFound module(s) trouvé(s) en ${vWatch.elapsedMilliseconds} ms',
    );
  }

  /// Adresses IPv4 de réseau privé du téléphone.
  Future<List<String>> _localAddresses() async {
    try {
      final vInterfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);

      return [
        for (final vInterface in vInterfaces)
          for (final vAddress in vInterface.addresses)
            if (isPrivateAddress(vAddress.address)) vAddress.address,
      ];
    } on SocketException catch (pError) {
      await _note('recherche : liste des interfaces impossible (${socketProblem(pError)})');

      return const [];
    }
  }

  Stream<String> _discoverUdp(List<String> pLocals, Set<String> pSeen) async* {
    final RawDatagramSocket vSocket;
    try {
      vSocket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    } on SocketException catch (pError) {
      await _note('recherche : socket UDP impossible (${socketProblem(pError)})');
      return;
    }
    vSocket.broadcastEnabled = true;
    final vTargets = {'255.255.255.255', for (final vLocal in pLocals) ?subnetBroadcast(vLocal)};
    for (final vTarget in vTargets) {
      try {
        vSocket.send(
          utf8.encode('DAIKIN_UDP/common/basic_info'),
          InternetAddress(vTarget),
          _discoveryPort,
        );
      } on SocketException catch (pError) {
        await _note(
          'recherche : envoi UDP vers ${maskHost(vTarget)} refusé (${socketProblem(pError)})',
        );
      }
    }
    final vEnd = DateTime.now().add(_discoveryWindow);
    try {
      await for (final vEvent in vSocket.timeout(
        _discoveryWindow,
        onTimeout: (pSink) => pSink.close(),
      )) {
        if (vEvent == RawSocketEvent.read) {
          final vDatagram = vSocket.receive();
          if (vDatagram != null &&
              isPrivateAddress(vDatagram.address.address) &&
              pSeen.add(vDatagram.address.address)) {
            await _note(
              'recherche : ${maskHost(vDatagram.address.address)} répond : '
              '${daikinIdentityNote(utf8.decode(vDatagram.data, allowMalformed: true))}',
            );
            yield vDatagram.address.address;
          }
        }
        if (DateTime.now().isAfter(vEnd)) {
          break;
        }
      }
    } finally {
      vSocket.close();
    }
  }

  /// Interroge chaque adresse du réseau de la maison par HTTP, quelques dizaines à la fois.
  Stream<String> _discoverBySweep(List<String> pLocals, Set<String> pSeen) async* {
    final vHosts = <String>{for (final vLocal in pLocals) ...subnetHosts(vLocal)}..removeAll(pSeen);
    final vList = vHosts.toList();
    await _note('recherche : balayage de ${vList.length} adresse(s)');
    for (var vStart = 0; vStart < vList.length; vStart += _sweepBatch) {
      final vBatch = vList.skip(vStart).take(_sweepBatch);
      final vFound = await Future.wait(vBatch.map(_isDaikin));
      var vIndex = 0;
      for (final vHost in vBatch) {
        if (vFound[vIndex++] && pSeen.add(vHost)) {
          yield vHost;
        }
      }
    }
  }

  /// Vrai si l'adresse répond comme un module Daikin ; les délais sont courts pour tout balayer.
  Future<bool> _isDaikin(String pHost) async {
    final vClient = HttpClient()..connectionTimeout = _sweepTimeout;
    try {
      final vRequest = await vClient
          .getUrl(Uri.parse('http://$pHost/common/basic_info'))
          .timeout(_sweepTimeout);
      final vResponse = await vRequest.close().timeout(_sweepTimeout);
      if (vResponse.statusCode != 200) {
        return false;
      }
      final vBody = await vResponse.transform(utf8.decoder).join().timeout(_sweepTimeout);

      return vBody.contains('ret=OK');
    } on Object {
      return false;
    } finally {
      vClient.close(force: true);
    }
  }
}
