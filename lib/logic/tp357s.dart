/// Protocole d'historique du TP357S, relevé sur l'échange de l'appli du fabricant (journal HCI du
/// 12/12/2026) et vérifié sur l'export CSV du même capteur : 3 441 relevés sur 3 441 concordent.
///
/// Séquence, écrite sans réponse sur `…2b11` après abonnement à `…2b10` : mise à l'heure,
/// deux demandes courtes, puis la demande d'historique. Le capteur répond par une trame `a5 01 13 5a`
/// et par des trames de 20 octets.
library;

/// Trame d'un message de contrôle : `cc cc`, type, longueur, deux zéros, charge, somme, `66 66`.
List<int> tp357sFrame(int pType, List<int> pPayload) {
  var vSum = pType + pPayload.length;
  for (final vByte in pPayload) {
    vSum += vByte;
  }

  return [0xcc, 0xcc, pType, pPayload.length, 0, 0, ...pPayload, vSum & 0xff, 0x66, 0x66];
}

List<int> _stamp(DateTime pNow) => [
  pNow.year % 100,
  pNow.month,
  pNow.day,
  pNow.hour,
  pNow.minute,
  pNow.second,
];

/// Mise à l'heure du capteur : `a5`, date et heure sur six octets, jour de la semaine (1 lundi à 7
/// dimanche, d'après un samedi relevé à 6), `01 5a`.
List<int> tp357sTimeSync(DateTime pNow) => [0xa5, ..._stamp(pNow), pNow.weekday, 0x01, 0x5a];

/// Demande courte envoyée par l'appli du fabricant avant l'historique (rôle encore inconnu).
List<int> tp357sHello() => tp357sFrame(0x02, [0x01]);

/// Deuxième demande courte (rôle encore inconnu).
List<int> tp357sInfo() => tp357sFrame(0x04, const []);

/// Demande d'historique : l'heure du téléphone puis la fenêtre demandée en minutes, sur deux
/// octets petit-boutistes. L'appli du fabricant demande 28 800 minutes (20 jours).
List<int> tp357sHistoryRequest(DateTime pNow, int pWindowMinutes) =>
    tp357sFrame(0x01, [0, ..._stamp(pNow), pWindowMinutes & 0xff, (pWindowMinutes >> 8) & 0xff]);

/// Fenêtres essayées par le relevé de l'historique : 20 jours comme l'appli du fabricant,
/// 24 heures et 1 heure.
const tp357sWindows = [28800, 1440, 60];

/// Vrai pour un TP357S, seul modèle qui garde un historique que l'appli sait relire.
bool isTp357sName(String pName) => pName.toUpperCase().startsWith('TP357S');
