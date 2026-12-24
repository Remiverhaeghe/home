/// Journal local des erreurs de l'appli : une ligne par erreur, sans donnée de la maison.
library;

import 'dart:convert';

/// Version de l'appli affichée dans « À propos » ; la même que celle de `pubspec.yaml`.
const appVersion = '0.1.0';

/// Numéro de construction de l'APK (celui de la CI) ; « dev » hors CI.
const appBuild = String.fromEnvironment('APP_BUILD', defaultValue: 'dev');

/// Début du commit construit ; « local » hors CI.
const appCommit = String.fromEnvironment('APP_COMMIT', defaultValue: 'local');

/// Version complète, écrite en tête de chaque journal exporté : `0.1.0 (build 123, commit abc1234)`.
const appVersionFull = '$appVersion (build $appBuild, commit $appCommit)';

/// Texte d'un journal exporté, précédé de la version de l'APK.
String withVersionHeader(String pText) => 'Home $appVersionFull\n$pText';

/// Nombre de lignes gardées dans le journal.
const maxLogLines = 300;

/// Longueur maximale du message d'une erreur dans le journal.
const maxMessageLength = 200;

final _ipv4 = RegExp(r'\b\d{1,3}(?:\.\d{1,3}){3}\b');

/// Message nettoyé pour le journal : adresses réseau masquées, une seule ligne, longueur limitée.
/// Les adresses et les noms de la maison n'ont rien à faire dans un fichier que l'on peut partager.
String cleanErrorMessage(String pMessage) {
  final vOneLine = pMessage.replaceAll(_ipv4, '***').replaceAll(RegExp(r'\s+'), ' ').trim();

  return vOneLine.length <= maxMessageLength
      ? vOneLine
      : '${vOneLine.substring(0, maxMessageLength)}…';
}

/// Les premières lignes de la pile qui viennent de l'appli elle-même (`package:home/`).
List<String> appFrames(StackTrace? pStack, {int pMax = 4}) => [
  for (final vLine in (pStack?.toString() ?? '').split('\n'))
    if (vLine.contains('package:home/')) vLine.trim(),
].take(pMax).toList();

/// Une entrée du journal : date, type d'erreur, message nettoyé, puis les lignes de la pile.
String errorEntry(DateTime pAt, Object pError, StackTrace? pStack) {
  final vDate =
      '${pAt.year}-${pAt.month.toString().padLeft(2, '0')}-${pAt.day.toString().padLeft(2, '0')} '
      '${pAt.hour.toString().padLeft(2, '0')}:${pAt.minute.toString().padLeft(2, '0')}';
  final vLines = [
    '$vDate ${pError.runtimeType} ${cleanErrorMessage('$pError')}',
    for (final vFrame in appFrames(pStack)) '    $vFrame',
  ];

  return vLines.join('\n');
}

/// Faut-il écrire au journal à ce nombre de tours manqués d'affilée ? Au troisième, puis une fois
/// par heure (12 tours de 5 minutes) : assez pour comprendre, sans noyer les vraies erreurs.
bool shouldLogMiss(int pMisses) => pMisses == 3 || (pMisses > 3 && pMisses % 12 == 0);

/// Taille maximale d'un journal en octets : un journal ne grossit pas au-delà, quelle que soit la
/// longueur de ses lignes.
const maxLogBytes = 200 * 1024;

/// Longueur maximale d'une ligne de journal, en caractères.
const maxLogLineLength = 2000;

/// Ne garde que les [pMax] dernières lignes, et pas plus de [pMaxBytes] octets : les plus anciennes
/// partent d'abord, une ligne démesurée est coupée.
String trimLog(String pLog, {int pMax = maxLogLines, int pMaxBytes = maxLogBytes}) {
  var vLines = pLog.split('\n');
  if (vLines.length > pMax) {
    vLines = vLines.sublist(vLines.length - pMax);
  }
  vLines = [
    for (final vLine in vLines)
      vLine.length > maxLogLineLength ? '${vLine.substring(0, maxLogLineLength)}…' : vLine,
  ];
  var vBytes = 0;
  var vFrom = vLines.length;
  while (vFrom > 0) {
    final vNext = vBytes + utf8.encode(vLines[vFrom - 1]).length + 1;
    if (vNext > pMaxBytes && vFrom < vLines.length) {
      break;
    }
    vBytes = vNext;
    vFrom--;
  }

  return vLines.sublist(vFrom).join('\n');
}
