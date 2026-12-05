/// Journal détaillé : ce que fait l'appli, ligne par ligne, quand on l'a activé. Pas d'adresse
/// complète : un capteur y est désigné par son identifiant court (« TP357S (5D8A) »), suivi de sa
/// pièce et de son étage (`log_labels.dart`), une clim par son adresse masquée et son nom.
library;

import 'error_log.dart';

/// Nombre de lignes gardées dans le journal détaillé.
const maxDetailLines = 600;

/// Une ligne : date et heure à la seconde, sujet, message nettoyé.
String detailEntry(DateTime pAt, String pTopic, String pMessage) {
  String two(int pValue) => pValue.toString().padLeft(2, '0');
  final vDate =
      '${pAt.year}-${two(pAt.month)}-${two(pAt.day)} '
      '${two(pAt.hour)}:${two(pAt.minute)}:${two(pAt.second)}';

  return '$vDate [$pTopic] ${cleanErrorMessage(pMessage)}';
}

/// Longueur de « 2026-12-03 18:30:44 » : le reste de la ligne est le sujet et le message.
const _stampLength = 19;
final _repeatSuffix = RegExp(r' \(×(\d+)\)$');

/// Ajoute [pLine] au journal [pOld]. Quand elle répète la dernière ligne (même sujet, même
/// message), elle ne s'ajoute pas : la dernière ligne garde son heure et gagne « (×N) ». Un capteur
/// bavard remplissait les 200 lignes avec la même phrase.
String appendDetail(String pOld, String pLine) {
  if (pOld.isEmpty) {
    return pLine;
  }
  final vBreak = pOld.lastIndexOf('\n');
  final vLast = vBreak < 0 ? pOld : pOld.substring(vBreak + 1);
  final vCount = _repeatSuffix.firstMatch(vLast);
  final vBase = vCount == null ? vLast : vLast.substring(0, vCount.start);
  if (vBase.length > _stampLength &&
      pLine.length > _stampLength &&
      vBase.substring(_stampLength) == pLine.substring(_stampLength)) {
    final vTimes = (vCount == null ? 1 : int.parse(vCount.group(1)!)) + 1;
    final vHead = vBreak < 0 ? '' : '${pOld.substring(0, vBreak)}\n';

    return '$vHead$vBase (×$vTimes)';
  }

  return '$pOld\n$pLine';
}
