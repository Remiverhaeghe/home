/// Résumé d'une demande d'historique à un capteur, pour le journal détaillé : assez de trames brutes
/// pour décoder les dates des relevés en les comparant à un export de l'appli ThermoPro, sans
/// recopier des milliers de lignes.
library;

import 'tp357.dart';

/// Nombre de trames du début recopiées en entier.
const captureHead = 12;

/// Nombre de trames de la fin recopiées en entier.
const captureTail = 4;

/// Lignes du journal pour [pFrames] reçues en [pElapsed] pour la période [pPeriod].
List<String> historyCaptureNotes(
  List<List<int>> pFrames,
  HistoryPeriod pPeriod,
  Duration pElapsed,
) {
  final vSeconds = (pElapsed.inMilliseconds / 1000).toStringAsFixed(1);
  if (pFrames.isEmpty) {
    return ['historique ${pPeriod.name} : aucune trame reçue en $vSeconds s'];
  }
  final vRecords = pFrames
      .map((pFrame) => parseHistoryFrame(pFrame, pPeriod)?.length ?? 0)
      .fold<int>(0, (pSum, pCount) => pSum + pCount);
  // Deux octets d'en-tête après l'octet de la demande : sans doute la position des relevés
  final vHeaders = [
    for (final vFrame in pFrames)
      if (vFrame.length >= 3) vFrame[1] | (vFrame[2] << 8),
  ];
  final rLines = <String>[
    'historique ${pPeriod.name} : ${pFrames.length} trame(s), $vRecords relevé(s) décodé(s), '
        '$vSeconds s'
        '${vHeaders.isEmpty ? '' : ', en-tête de ${vHeaders.reduce((pA, pB) => pA < pB ? pA : pB)} '
                  'à ${vHeaders.reduce((pA, pB) => pA > pB ? pA : pB)}'}',
  ];
  for (var vIndex = 0; vIndex < pFrames.length; vIndex++) {
    final vInHead = vIndex < captureHead;
    final vInTail = vIndex >= pFrames.length - captureTail;
    if (vInHead || vInTail) {
      rLines.add('historique ${pPeriod.name} trame ${vIndex + 1} : ${hexOf(pFrames[vIndex])}');
    }
  }

  return rLines;
}
