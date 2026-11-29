import 'dart:io';

import 'package:permission_handler/permission_handler.dart';

/// Demande l'accès au réseau local (Android 17 et après) et renvoie l'état en texte pour le
/// journal. Ne bloque jamais : sur les versions plus anciennes la permission n'existe pas et la
/// demande peut répondre « refusée » alors que le réseau marche. C'est la connexion elle-même qui
/// dit si Android la refuse (voir [socketProblem]).
Future<String> requestLocalNetwork() async {
  try {
    return (await Permission.accessLocalNetwork.request()).name;
  } on Object catch (pError) {
    return 'indisponible (${pError.runtimeType})';
  }
}

/// Motif lisible d'un échec de connexion, avec le code du système : 1 et 13 (EPERM, EACCES) sont
/// les refus d'Android, 111 une adresse qui ne répond pas, 113 un appareil introuvable.
String socketProblem(SocketException pError) {
  final vCode = pError.osError?.errorCode;
  final vMessage = pError.osError?.message ?? pError.message;
  if (vCode == 1 || vCode == 13) {
    return 'permission refusée par Android (code $vCode)';
  }

  return 'injoignable ($vMessage${vCode == null ? '' : ', code $vCode'})';
}
