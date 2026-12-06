/// Dossier d'échange entre deux téléphones sans serveur : le téléphone relais, resté à la maison,
/// y dépose ses relevés et ses alertes ; le téléphone de poche les relit. Un outil de
/// synchronisation (Syncthing, Nextcloud, Drive) porte le dossier d'un téléphone à l'autre.
library;

import 'dart:math';

import 'alert_history.dart';
import 'alerts.dart';
import 'reading.dart';

/// Le relais dépose ses relevés au plus toutes les dix minutes.
const exchangeEvery = Duration(minutes: 10);

final _exchangeName = RegExp(r'^home-releves-([a-z0-9]{4,12})\.json$');
final _alertsName = RegExp(r'^home-alertes-([a-z0-9]{4,12})\.jsonl$');

String exchangeFileFor(String pTag) => 'home-releves-$pTag.json';

String alertsFileFor(String pTag) => 'home-alertes-$pTag.jsonl';

/// Identifiant de l'appareil qui a écrit un fichier de relevés, null si le nom n'est pas le bon.
String? exchangeTagOf(String pFileName) => _exchangeName.firstMatch(pFileName)?.group(1);

/// Identifiant de l'appareil qui a écrit un fichier d'alertes, null si le nom n'est pas le bon.
String? alertsTagOf(String pFileName) => _alertsName.firstMatch(pFileName)?.group(1);

/// Nouvel identifiant d'appareil : six caractères, sans lien avec l'appareil ni son propriétaire.
String newDeviceTag(Random pRandom) {
  const vDigits = '0123456789abcdef';

  return [
    for (var vIndex = 0; vIndex < 6; vIndex++) vDigits[pRandom.nextInt(vDigits.length)],
  ].join();
}

/// Le dépôt est dû quand aucun n'a eu lieu, ou que le dernier a plus de [exchangeEvery].
bool exchangeDue(DateTime? pLast, DateTime pNow) =>
    pLast == null || pNow.difference(pLast) >= exchangeEvery;

/// Au-delà de ce délai sans relevé venu du relais, Home le dit : le téléphone relais est éteint,
/// sans Bluetooth ou hors Wi-Fi, et plus rien ne remonte pendant l'absence.
const relaySilentAfter = Duration(hours: 3);

/// Alerte « téléphone relais muet » à l'instant [pNow], d'après le relevé le plus récent venu du
/// relais [pLastRelayReading]. Null quand aucun relevé n'est jamais venu (pas de relais installé)
/// ou que le dernier est assez récent. La valeur est le nombre d'heures de silence.
SensorAlert? relayPhoneSilentAlert(DateTime? pLastRelayReading, DateTime pNow) {
  if (pLastRelayReading == null || pNow.difference(pLastRelayReading) < relaySilentAfter) {
    return null;
  }

  return SensorAlert(
    sensorName: 'Téléphone relais',
    kind: AlertKind.relayPhoneSilent,
    value: pNow.difference(pLastRelayReading).inHours.toDouble(),
  );
}

/// Date du relevé le plus récent de tous les capteurs, null sans relevé.
DateTime? latestReading(List<Sensor> pSensors) {
  DateTime? rLatest;
  for (final vSensor in pSensors) {
    final vLast = vSensor.last?.at;
    if (vLast != null && (rLatest == null || vLast.isAfter(rLatest))) {
      rLatest = vLast;
    }
  }

  return rLatest;
}

/// Alertes déposées après [pSeen]. Sans date vue (première lecture), aucune n'est nouvelle : on
/// ne réveille pas le téléphone pour des alertes anciennes.
List<AlertEntry> unseenAlerts(List<AlertEntry> pEntries, DateTime? pSeen) => pSeen == null
    ? const []
    : [
        for (final vEntry in pEntries)
          if (vEntry.at.isAfter(pSeen)) vEntry,
      ];

/// Une alerte du relais, telle que la notification la reprend.
SensorAlert alertOf(AlertEntry pEntry) =>
    SensorAlert(sensorName: pEntry.sensorName, kind: pEntry.kind);

/// Motif lisible d'un échec d'accès au dossier : 1 et 13 (EPERM, EACCES) sont les refus d'Android.
String folderProblem(String pMessage, int? pCode) => pCode == 1 || pCode == 13
    ? 'accès refusé par Android (code $pCode) : donne l\'accès à tous les fichiers à Home'
    : 'dossier inutilisable ($pMessage${pCode == null ? '' : ', code $pCode'})';

/// Ce que l'appli sait du dernier dépôt et de la dernière lecture.
class ExchangeState {
  const ExchangeState({this.lastPublish, this.lastRead, this.lastError, this.lastRelayReading});

  final DateTime? lastPublish;
  final DateTime? lastRead;

  /// Dernier problème rencontré, effacé par la réussite suivante.
  final String? lastError;

  /// Relevé le plus récent venu du relais.
  final DateTime? lastRelayReading;
}
