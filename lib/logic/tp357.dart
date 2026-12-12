/// Trames du thermo-hygromètre ThermoPro TP357, lues en Bluetooth basse consommation. Le format
/// vient des outils libres écrits à partir du capteur (pasky/tp357, tpy357), pas d'une notice du
/// fabricant : il se vérifie sur le capteur avec l'écran de diagnostic.
library;

/// Caractéristique où le capteur envoie ses trames (abonnement aux notifications).
const tp357NotifyCharacteristic = '00010203-0405-0607-0809-0a0b0c0d2b10';

/// Caractéristique où l'on écrit les demandes d'historique.
const tp357WriteCharacteristic = '00010203-0405-0607-0809-0a0b0c0d2b11';

/// Premier octet d'une trame de mesure en direct.
const tp357LiveHeader = 0xC2;

/// Température et humidité d'une trame.
typedef TempHumidity = ({double temp, double humidity});

bool isTp357Name(String pName) => pName.toUpperCase().startsWith('TP357');

/// Niveau de pile annoncé par le capteur : trois paliers, pas un pourcentage.
enum Tp357Battery { low, medium, full }

/// Palier de pile lu dans les données du fabricant de l'annonce (les deux premiers octets sont
/// l'identifiant du fabricant) : les deux bits de poids faible de l'octet 4, comme dans les outils
/// libres (ESPHome, Theengs). Établi pour le TP357 ; pour le TP357S, la ligne du journal donne les
/// octets bruts pour le vérifier. Null si l'annonce est trop courte ou la valeur inconnue.
Tp357Battery? parseAdvertisementBattery(List<int> pManufacturerData) {
  if (pManufacturerData.length < 5) {
    return null;
  }

  return switch (pManufacturerData[4] & 0x3) {
    0 => Tp357Battery.low,
    1 => Tp357Battery.medium,
    2 => Tp357Battery.full,
    _ => null,
  };
}

/// Mesure en direct : température aux octets 3 et 4 (entier signé, petit-boutiste, dixièmes de
/// degré), humidité à l'octet 5. Null pour toute autre trame.
TempHumidity? parseLiveFrame(List<int> pFrame) {
  if (pFrame.length < 6 || pFrame[0] != tp357LiveHeader) {
    return null;
  }
  final vRaw = pFrame[3] | (pFrame[4] << 8);
  final vSigned = vRaw >= 0x8000 ? vRaw - 0x10000 : vRaw;
  final vHumidity = pFrame[5];
  if (vHumidity > 100) {
    return null;
  }

  return (temp: vSigned / 10, humidity: vHumidity.toDouble());
}

/// Durée d'historique demandée au capteur.
enum HistoryPeriod { day, week, year }

/// Octet d'opération de chaque période, repris dans l'en-tête des trames de réponse.
int historyOpcode(HistoryPeriod pPeriod) => switch (pPeriod) {
  HistoryPeriod.day => 0xA7,
  HistoryPeriod.week => 0xA6,
  HistoryPeriod.year => 0xA8,
};

/// Octet de contrôle qui ferme la demande, propre à chaque période.
int _historyCheck(HistoryPeriod pPeriod) => switch (pPeriod) {
  HistoryPeriod.day => 0x7A,
  HistoryPeriod.week => 0x6A,
  HistoryPeriod.year => 0x8A,
};

/// Demande d'historique : opération, `01 00`, octet de contrôle.
List<int> historyRequest(HistoryPeriod pPeriod) => [
  historyOpcode(pPeriod),
  0x01,
  0x00,
  _historyCheck(pPeriod),
];

/// Relevés d'une trame d'historique : en-tête de 4 octets, puis des relevés de 3 octets
/// (température sur deux octets, humidité sur un). Un relevé vide (`FF FF`) vaut null. La date des
/// relevés n'est pas décodée : le capteur ne la donne pas clairement, c'est le lot suivant.
/// Renvoie null si la trame ne répond pas à la période demandée.
List<TempHumidity?>? parseHistoryFrame(List<int> pFrame, HistoryPeriod pPeriod) {
  if (pFrame.length < 4 || pFrame[0] != historyOpcode(pPeriod)) {
    return null;
  }
  final rRecords = <TempHumidity?>[];
  for (var vAt = 4; vAt + 3 <= pFrame.length; vAt += 3) {
    if (pFrame[vAt] == 0xFF && pFrame[vAt + 1] == 0xFF) {
      rRecords.add(null);
      continue;
    }
    final vRaw = pFrame[vAt] | (pFrame[vAt + 1] << 8);
    final vSigned = vRaw >= 0x8000 ? vRaw - 0x10000 : vRaw;
    rRecords.add((temp: vSigned / 10, humidity: pFrame[vAt + 2].toDouble()));
  }

  return rRecords;
}

/// Octets en hexadécimal, séparés par des espaces, pour l'écran de diagnostic.
String hexOf(List<int> pBytes) =>
    pBytes.map((pByte) => pByte.toRadixString(16).padLeft(2, '0')).join(' ');

/// Service Bluetooth standard « Battery Service » et sa caractéristique « Battery Level » : si le
/// capteur les expose, le niveau de pile se lit sans décoder de trame.
const batteryServiceId = '0000180f';
const batteryLevelId = '00002a19';

/// Une ligne du journal détaillé pour une trame : sa taille et ses octets en hexadécimal, de quoi
/// retrouver un éventuel niveau de pile dans les octets que la mesure n'utilise pas.
String frameTrace(List<int> pFrame) => 'trame de ${pFrame.length} octets : ${hexBytes(pFrame)}';

/// Octets en hexadécimal, séparés par des espaces.
String hexBytes(List<int> pBytes) =>
    pBytes.map((pByte) => pByte.toRadixString(16).padLeft(2, '0')).join(' ');

/// Une ligne du journal détaillé pour l'annonce Bluetooth d'un capteur : c'est là, et non dans la
/// trame de mesure, que les outils libres lisent le niveau de pile des ThermoPro. [pServiceData]
/// associe l'identifiant d'un service aux octets annoncés.
String advertisementTrace(
  String pName,
  Map<String, List<int>> pServiceData,
  List<int> pManufacturerData,
) {
  final vService = pServiceData.isEmpty
      ? 'aucun'
      : pServiceData.entries
            .map((pEntry) => '${pEntry.key} : ${hexBytes(pEntry.value)}')
            .join(', ');
  final vManufacturer = pManufacturerData.isEmpty ? 'aucun' : hexBytes(pManufacturerData);
  final vBattery = parseAdvertisementBattery(pManufacturerData);

  return 'annonce de $pName : données de service $vService, données du fabricant $vManufacturer, '
      'pile décodée ${vBattery?.name ?? 'inconnue'}';
}

/// Une ligne du journal détaillé pour les services d'un capteur, et le niveau de pile signalé quand
/// le service standard est présent.
String servicesTrace(List<({String id, List<String> characteristics})> pServices) {
  final vHasBattery = pServices.any(
    (pService) =>
        pService.id.startsWith(batteryServiceId) &&
        pService.characteristics.any((pId) => pId.startsWith(batteryLevelId)),
  );

  return 'services : ${pServices.length}, niveau de pile standard '
      '${vHasBattery ? 'présent' : 'absent'} ('
      '${pServices.map((pService) => pService.id.substring(0, 8)).join(', ')})';
}

/// Vrai pour les services du capteur où le relevé du protocole a le droit d'écrire : jamais le
/// service de mise à jour du micrologiciel.
bool isProbeWritableService(String pServiceId) {
  final vId = pServiceId.toLowerCase();

  return vId.startsWith('00010203') || vId.startsWith('000001bf');
}

/// Une ligne du relevé du protocole : la caractéristique et ses droits.
String characteristicTrace({
  required String service,
  required String characteristic,
  required bool readable,
  required bool write,
  required bool writeNoResponse,
  required bool notify,
  required bool indicate,
}) {
  final vRights = [
    if (readable) 'lecture',
    if (write) 'écriture',
    if (writeNoResponse) 'écriture sans réponse',
    if (notify) 'notification',
    if (indicate) 'indication',
  ];

  return 'service $service, caractéristique $characteristic : '
      '${vRights.isEmpty ? 'aucun droit' : vRights.join(', ')}';
}

