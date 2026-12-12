/// Décodage de la réponse d'historique d'un TP357S (protocole décrit dans `tp357s.dart`).
library;

import 'reading.dart';

/// Écart en minutes entre deux trames de relevés, d'après la fenêtre demandée et le nombre de trames
/// reçues : 28 800 minutes en 576 trames donnent 50. Sert à dater les trames, qui portent 6 minutes
/// consécutives chacune.
int tp357sSpacing(int pWindowMinutes, int pDataFrames) {
  if (pDataFrames <= 0) {
    return 1;
  }

  final vSpacing = pWindowMinutes ~/ pDataFrames;

  return vSpacing < 1 ? 1 : vSpacing;
}

/// Relevés d'une réponse d'historique, du plus ancien au plus récent.
///
/// [pFrames] : les notifications reçues après la demande. Seules comptent la trame d'en-tête
/// (`cc cc 01 …`, 4 relevés à partir de l'octet 7) puis les trames de 20 octets (6 relevés chacune,
/// du plus récent au plus ancien) ; la mesure en direct et l'accusé de 4 octets sont ignorés.
/// [pRequestedAt] : l'heure écrite dans la demande. Le premier relevé de l'en-tête a une minute de
/// moins, puis chaque trame suivante recule de [pSpacingMinutes]. Un relevé hors de -40 à 80 °C ou
/// de 0 à 100 % est ignoré.
List<Reading> decodeTp357sHistory(
  List<List<int>> pFrames,
  DateTime pRequestedAt, {
  required int pSpacingMinutes,
}) {
  final rReadings = <Reading>[];
  final vFrames = _lastResponse(pFrames);
  final vStart = DateTime(
    pRequestedAt.year,
    pRequestedAt.month,
    pRequestedAt.day,
    pRequestedAt.hour,
    pRequestedAt.minute,
  ).subtract(const Duration(minutes: 1));
  var vSeenHeader = false;
  var vBurst = -1;
  for (final vFrame in vFrames) {
    if (_isHeader(vFrame)) {
      vSeenHeader = true;
      vBurst = -1;
      _addRecords(rReadings, vFrame, 7, vStart);

      continue;
    }
    if (!vSeenHeader || vFrame.length != 20) {
      continue;
    }
    vBurst++;
    _addRecords(rReadings, vFrame, 0, vStart.subtract(Duration(minutes: pSpacingMinutes * (vBurst + 1))));
  }
  rReadings.sort((pA, pB) => pA.at.compareTo(pB.at));

  return rReadings;
}

bool _isHeader(List<int> pFrame) =>
    pFrame.length >= 7 && pFrame[0] == 0xcc && pFrame[1] == 0xcc && pFrame[2] == 0x01;

/// Trames de la dernière réponse : le capteur reprend parfois sa réponse au début (l'en-tête
/// revient), la dernière reprise est la plus complète.
List<List<int>> _lastResponse(List<List<int>> pFrames) {
  final vIndex = pFrames.lastIndexWhere(_isHeader);

  return vIndex < 0 ? const [] : pFrames.sublist(vIndex);
}

/// Nombre de trames de relevés de la dernière réponse, en-tête non compté.
int tp357sDataFrames(List<List<int>> pFrames) =>
    _lastResponse(pFrames).where((pFrame) => pFrame.length == 20 && !_isHeader(pFrame)).length;

/// Ajoute les relevés complets de [pFrame] à partir de [pOffset] ; le premier est à [pNewest], les
/// suivants une minute plus tôt chacun.
void _addRecords(List<Reading> pOut, List<int> pFrame, int pOffset, DateTime pNewest) {
  final vFit = (pFrame.length - pOffset) ~/ 3;
  final vCount = vFit > 6 ? 6 : vFit;
  for (var vIndex = 0; vIndex < vCount; vIndex++) {
    final vAt = pOffset + 3 * vIndex;
    var vRaw = pFrame[vAt] | (pFrame[vAt + 1] << 8);
    if (vRaw >= 0x8000) {
      vRaw -= 0x10000;
    }
    final vTemp = vRaw / 10;
    final vHumidity = pFrame[vAt + 2];
    if (vTemp < -40 || vTemp > 80 || vHumidity > 100) {
      continue;
    }
    pOut.add(
      Reading(
        at: pNewest.subtract(Duration(minutes: vIndex)),
        temp: vTemp,
        humidity: vHumidity.toDouble(),
      ),
    );
  }
}

/// Trames reçues pour une fenêtre dans les lignes du relevé de l'historique (`fenêtre N minutes`,
/// puis `notification aa bb …`). Une ligne `fenêtre` d'une autre taille ferme la fenêtre.
List<List<int>> tp357sFramesOfWindow(List<String> pLines, int pWindowMinutes) {
  final rFrames = <List<int>>[];
  var vInside = false;
  for (final vLine in pLines) {
    if (vLine.startsWith('fenêtre ')) {
      vInside = vLine == 'fenêtre $pWindowMinutes minutes';
      continue;
    }
    if (!vInside || !vLine.startsWith('notification ')) {
      continue;
    }
    final vBytes = [
      for (final vPart in vLine.substring('notification '.length).split(' '))
        ?int.tryParse(vPart, radix: 16),
    ];
    if (vBytes.isNotEmpty) {
      rFrames.add(vBytes);
    }
  }

  return rFrames;
}

/// Garde un relevé par tranche de [pStepMinutes] minutes (le plus ancien), comme l'import d'un
/// export ThermoPro, pour ne pas alourdir le téléphone.
List<Reading> thinReadings(List<Reading> pReadings, {int pStepMinutes = 10}) {
  final vStepMs = pStepMinutes * Duration.millisecondsPerMinute;
  final vByStep = <int, Reading>{};
  for (final vReading in pReadings) {
    vByStep.update(
      vReading.at.millisecondsSinceEpoch ~/ vStepMs,
      (pOld) => vReading.at.isBefore(pOld.at) ? vReading : pOld,
      ifAbsent: () => vReading,
    );
  }

  return vByStep.values.toList()..sort((pA, pB) => pA.at.compareTo(pB.at));
}

/// Tous les relevés des fenêtres [pWindows] d'un relevé d'historique (lignes `fenêtre …` puis
/// `notification …`), allégés au pas de [pStepMinutes] minutes. Chaque fenêtre est datée avec son
/// propre écart entre trames.
List<Reading> readingsFromProbe(
  List<String> pLines,
  List<int> pWindows,
  DateTime pRequestedAt, {
  int pStepMinutes = 10,
}) {
  final vAll = <Reading>[];
  for (final vWindow in pWindows) {
    final vFrames = tp357sFramesOfWindow(pLines, vWindow);
    final vData = tp357sDataFrames(vFrames);
    vAll.addAll(
      decodeTp357sHistory(
        vFrames,
        pRequestedAt,
        pSpacingMinutes: tp357sSpacing(vWindow, vData),
      ),
    );
  }

  return thinReadings(vAll, pStepMinutes: pStepMinutes);
}
