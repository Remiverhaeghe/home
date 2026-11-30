/// Trame d'un thermo-hygromètre Xiaomi (LYWSD03MMC) passé sous le micrologiciel libre ATC, en
/// annonce Bluetooth (service 0x181A, format « ATC1441 »). Le format vient de la documentation du
/// projet libre, pas d'une notice du fabricant : il n'a pas été vérifié sur un capteur.
library;

/// Mesure d'une trame : adresse du capteur, température, humidité et pile.
typedef AtcReading = ({
  String mac,
  double temp,
  double humidity,
  int batteryPercent,
  int batteryMilliVolts,
});

/// Taille d'une trame ATC1441.
const atcFrameLength = 13;

/// Décode une trame : adresse (6 octets), température (entier signé, grand-boutiste, dixièmes de
/// degré), humidité, pile en % puis en mV (grand-boutiste), compteur. Null pour une trame trop
/// courte ou aux valeurs impossibles.
AtcReading? parseAtcFrame(List<int> pFrame) {
  if (pFrame.length < atcFrameLength) {
    return null;
  }
  final vRaw = (pFrame[6] << 8) | pFrame[7];
  final vSigned = vRaw >= 0x8000 ? vRaw - 0x10000 : vRaw;
  final vHumidity = pFrame[8];
  final vBattery = pFrame[9];
  if (vHumidity > 100 || vBattery > 100) {
    return null;
  }
  final vMac = [
    for (var vIndex = 0; vIndex < 6; vIndex++)
      pFrame[vIndex].toRadixString(16).padLeft(2, '0').toUpperCase(),
  ].join(':');

  return (
    mac: vMac,
    temp: vSigned / 10,
    humidity: vHumidity.toDouble(),
    batteryPercent: vBattery,
    batteryMilliVolts: (pFrame[10] << 8) | pFrame[11],
  );
}

/// Pile en dessous de laquelle le capteur est dit faible, en %.
const atcLowBattery = 15;

bool isAtcBatteryLow(AtcReading pReading) => pReading.batteryPercent <= atcLowBattery;

/// Nom sous lequel un capteur Xiaomi est rangé : les trois derniers octets de son adresse
/// suffisent à le reconnaître parmi les autres.
String xiaomiSensorName(String pMac) {
  final vParts = pMac.split(':');
  final vTail = vParts.length >= 3 ? vParts.sublist(vParts.length - 3).join('') : pMac;

  return 'Xiaomi $vTail';
}
