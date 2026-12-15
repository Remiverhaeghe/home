/// Relevé interrompu : quand tous les capteurs suivis sont muets en même temps, ce n'est pas chaque
/// capteur qui a un souci, c'est le relevé lui-même. Une seule ligne de journal par épisode (au
/// lieu d'une par capteur et par heure), la cause probable, et une notification quand ça dure.
library;

import 'read_health.dart';
import 'error_kind.dart';

/// Cause probable d'un relevé interrompu, de la plus certaine à la plus incertaine.
enum ReadCause { bluetoothOff, noPermission, locationOff, batterySaver, silent }

/// Cause probable d'après l'état du Bluetooth (noms de `BleStatus`) et l'exemption d'économie de
/// batterie. Radio prête et exemption donnée : les capteurs eux-mêmes ne répondent pas.
ReadCause readCause({required String pRadio, required bool pExempt}) => switch (pRadio) {
  'poweredOff' => ReadCause.bluetoothOff,
  'unauthorized' => ReadCause.noPermission,
  'locationServicesDisabled' => ReadCause.locationOff,
  _ => pExempt ? ReadCause.silent : ReadCause.batterySaver,
};

String readCauseText(ReadCause pCause) => switch (pCause) {
  ReadCause.bluetoothOff => 'Bluetooth coupé',
  ReadCause.noPermission => 'accès Bluetooth refusé à Home',
  ReadCause.locationOff => 'localisation coupée (Android l\'exige pour le Bluetooth)',
  ReadCause.batterySaver => 'économie de batterie active pour Home, Android peut couper le relevé',
  ReadCause.silent =>
    'Bluetooth prêt, mais aucun capteur ne répond : téléphone loin de la maison, ou capteurs '
        'éteints',
};

/// Heure du dernier relevé réussi, tous capteurs confondus ; null si aucun n'a jamais réussi.
DateTime? lastReadOk(ReadHealth pHealth) {
  DateTime? rLast;
  for (final vSensor in pHealth.sensors.values) {
    final vOk = vSensor.lastOk;
    if (vOk != null && (rLast == null || vOk.isAfter(rLast))) {
      rLast = vOk;
    }
  }

  return rLast;
}

/// Durée lisible : « 40 min », « 3 h 10 », « 2 j 4 h ».
String outageDuration(Duration pFor) {
  final vMinutes = pFor.inMinutes;
  if (vMinutes < 60) {
    return '$vMinutes min';
  }
  if (vMinutes < 24 * 60) {
    final vRest = vMinutes % 60;

    return '${vMinutes ~/ 60} h${vRest == 0 ? '' : ' ${vRest.toString().padLeft(2, '0')}'}';
  }
  final vHours = (vMinutes % (24 * 60)) ~/ 60;

  return '${vMinutes ~/ (24 * 60)} j${vHours == 0 ? '' : ' $vHours h'}';
}

/// Écrit-on la ligne d'épisode à ce tour d'interruption ? Au troisième tour, après une heure
/// (12 tours de 5 minutes), puis toutes les six heures : un téléphone laissé loin des capteurs
/// pendant la journée ne doit pas noyer le journal d'une ligne par heure.
bool shouldLogOutage(int pRounds) =>
    pRounds == 3 || pRounds == 12 || (pRounds > 12 && pRounds % 72 == 0);

String _stamp(DateTime pAt) =>
    '${pAt.year}-${pAt.month.toString().padLeft(2, '0')}-${pAt.day.toString().padLeft(2, '0')} '
    '${pAt.hour.toString().padLeft(2, '0')}:${pAt.minute.toString().padLeft(2, '0')}';

/// Ligne du journal pour un relevé interrompu.
String outageEntry(
  DateTime pAt, {
  required int pFollowed,
  required Duration pFor,
  required ReadCause pCause,
}) =>
    '${_stamp(pAt)} Relevé en arrière-plan interrompu depuis ${outageDuration(pFor)} : '
    '$pFollowed capteur(s) sur $pFollowed sans mesure. Cause probable : ${readCauseText(pCause)}';

/// Une reprise ne s'écrit que si l'interruption a été écrite : une coupure de quelques minutes
/// (un tour ou deux) ne mérite ni l'une ni l'autre.
bool shouldLogResume(int pRounds) => pRounds >= 3;

/// Ligne du journal quand le relevé reprend.
String resumeEntry(DateTime pAt, Duration pFor) =>
    '${_stamp(pAt)} Relevé en arrière-plan repris après ${outageDuration(pFor)} d\'interruption';

/// Ligne unique pour les capteurs muets alors que d'autres répondent : rang, nom et tours manqués.
String silentSensorsEntry(
  DateTime pAt,
  List<({int rank, String name, int misses})> pSensors,
  Object pError,
) {
  final vList = pSensors.map(
    (pSensor) => '${pSensor.rank} (${pSensor.name}, ${pSensor.misses} tours)',
  );

  return '${_stamp(pAt)} Relevé en arrière-plan : capteur ${vList.join(', ')} sans mesure '
      '(${errorKind(pError)})';
}

/// Faut-il prévenir par notification ? À partir de [outageNotifyAfter] d'interruption, puis toutes
/// les [outageNotifyEvery] tant que ça dure. Quand la cause est sûre et qu'on peut y remédier tout
/// de suite (Bluetooth coupé, accès refusé, localisation coupée), l'alerte part dès
/// [outageNotifyFixable] : inutile d'attendre deux heures qu'un capteur manque.
const outageNotifyAfter = Duration(hours: 2);
const outageNotifyFixable = Duration(minutes: 15);
const outageNotifyEvery = Duration(hours: 6);

const _fixableCauses = {ReadCause.bluetoothOff, ReadCause.noPermission, ReadCause.locationOff};

bool outageNotifyDue(
  Duration pFor,
  DateTime? pLastNotified,
  DateTime pNow, {
  ReadCause pCause = ReadCause.silent,
}) {
  final vAfter = _fixableCauses.contains(pCause) ? outageNotifyFixable : outageNotifyAfter;

  return pFor >= vAfter &&
      (pLastNotified == null || pNow.difference(pLastNotified) >= outageNotifyEvery);
}

/// Titre et texte de la notification.
({String title, String body}) outageNotice(Duration pFor, ReadCause pCause) => switch (pCause) {
  ReadCause.bluetoothOff => (
    title: 'Bluetooth coupé : les capteurs ne sont plus relevés',
    body:
        'Aucun relevé depuis ${outageDuration(pFor)}. Rallume le Bluetooth du téléphone, '
        'le relevé reprendra tout seul.',
  ),
  _ => (
    title: 'Relevé interrompu depuis ${outageDuration(pFor)}',
    body:
        'Aucun capteur ne répond. Cause probable : ${readCauseText(pCause)}. '
        'Le relevé reprendra tout seul dès que possible.',
  ),
};

/// Capteurs sans relevé réussi depuis au moins [outageNotifyAfter] alors que le relevé tourne : un
/// capteur isolé muet, souvent sa pile ou sa portée. Du plus ancien au plus récent.
List<({String name, Duration silent})> silentSensors(
  ReadHealth pHealth,
  Iterable<String> pFollowed,
  DateTime pNow,
) {
  final rSilent = <({String name, Duration silent})>[];
  for (final vName in pFollowed) {
    final vLastOk = pHealth.of(vName).lastOk;
    if (vLastOk != null && pNow.difference(vLastOk) >= outageNotifyAfter) {
      rSilent.add((name: vName, silent: pNow.difference(vLastOk)));
    }
  }
  rSilent.sort((pA, pB) => pB.silent.compareTo(pA.silent));

  return rSilent;
}

/// Titre et texte de la notification pour des capteurs isolés muets. Le texte distingue ce que le
/// relevé sait : les autres capteurs répondent, donc le Bluetooth du téléphone marche.
({String title, String body}) silentSensorsNotice(
  List<({String name, Duration silent})> pSilent, {
  DateTime? pNow,
}) {
  String lastRead(Duration pSilent) {
    if (pNow == null) {
      return '';
    }
    final vAt = pNow.subtract(pSilent);

    return ', dernière lecture à ${vAt.hour.toString().padLeft(2, '0')} h '
        '${vAt.minute.toString().padLeft(2, '0')}';
  }

  final vList = pSilent
      .map((pS) => '${pS.name} (${outageDuration(pS.silent)}${lastRead(pS.silent)})')
      .join(', ');

  return (
    title: pSilent.length == 1
        ? 'Un capteur ne répond plus'
        : '${pSilent.length} capteurs ne répondent plus',
    body:
        '$vList. Les autres capteurs répondent : vérifie la pile du capteur muet, '
        'ou rapproche-le du téléphone.',
  );
}
