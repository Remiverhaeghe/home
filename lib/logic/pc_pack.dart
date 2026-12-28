/// Ce que « Tout envoyer au PC » dépose : le rapport de problème, la sauvegarde, le fichier
/// d'échange des capteurs que lisent les autres applis, et les journaux tels quels. Jamais les identifiants du cloud ni le jeton du pont : ils ne sont dans aucune
/// des listes ci-dessus.
library;

import 'backup.dart';

/// Un fichier à déposer.
class PackFile {
  const PackFile(this.name, this.text);

  final String name;
  final String text;
}

/// Journaux envoyés tels quels, s'ils existent : erreurs, détail, réglages changés, alertes et temps
/// de réponse du réseau, paliers de pile et signal des capteurs (noms de capteurs seulement).
const packLogNames = [
  'journal-erreurs.txt',
  'commandes_natives.jsonl',
  'journal-detail.txt',
  'journal-reglages.txt',
  'historique-alertes.jsonl',
  'temps-reponse.txt',
  'tours-bluetooth.txt',
  'piles.json',
  'piles-historique.json',
  'signal.json',
];

String _day(DateTime pAt) =>
    '${pAt.year}${pAt.month.toString().padLeft(2, '0')}${pAt.day.toString().padLeft(2, '0')}';

/// Fichiers du dépôt, nommés avec la date pour ne rien écraser d'un jour à l'autre. [pData] donne
/// le texte de chaque fichier de données de l'appli (voir [backupFileNames]), [pLogs] celui des
/// journaux présents. Un fichier vide n'est pas envoyé.
List<PackFile> buildPack({
  required DateTime pNow,
  required String pReportName,
  required String pReport,
  required Map<String, String> pData,
  required Map<String, String> pLogs,
  String pRooms = '',
}) {
  final vDay = _day(pNow);
  final vExchange = pData['capteurs.json'];

  return [
    PackFile(pReportName, pReport),
    if (pData.isNotEmpty) PackFile('home-sauvegarde-$vDay.json', backupJson(pData, pNow)),
    // Le fichier d'échange des capteurs : celui qu'Atelier lit
    if (vExchange != null && vExchange.isNotEmpty) PackFile('home-capteurs-$vDay.json', vExchange),
    // Les dimensions des pièces, que lit l'appli de travaux
    if (pRooms.isNotEmpty) PackFile('home-pieces-$vDay.json', pRooms),
    for (final vEntry in pLogs.entries)
      if (vEntry.value.isNotEmpty)
        PackFile('${_stem(vEntry.key)}-$vDay${_ext(vEntry.key)}', vEntry.value),
  ];
}

String _stem(String pName) {
  final vDot = pName.lastIndexOf('.');

  return vDot < 0 ? pName : pName.substring(0, vDot);
}

String _ext(String pName) {
  final vDot = pName.lastIndexOf('.');

  return vDot < 0 ? '' : pName.substring(vDot);
}

/// Fichier texte des trames brutes d'un capteur : un en-tête (capteur, période, nombre de trames,
/// date) puis une ligne hexadécimale par trame, de quoi décoder la pile ou l'historique sur le PC.
String framesDump({
  required String pDevice,
  required String pPeriod,
  required List<List<int>> pFrames,
  required DateTime pNow,
}) {
  final vBuffer = StringBuffer()
    ..writeln('capteur : $pDevice')
    ..writeln('période : $pPeriod')
    ..writeln('trames : ${pFrames.length}')
    ..writeln('date : ${pNow.toIso8601String()}');
  for (final vFrame in pFrames) {
    vBuffer.writeln(vFrame.map((pByte) => pByte.toRadixString(16).padLeft(2, '0')).join(' '));
  }

  return vBuffer.toString();
}

/// Texte déposé sur le PC pour un relevé du protocole : en-tête puis une ligne par fait.
String probeDump({required String pDevice, required List<String> pLines, required DateTime pNow}) {
  final vBuffer = StringBuffer()
    ..writeln('capteur : $pDevice')
    ..writeln('période : sonde')
    ..writeln('lignes : ${pLines.length}')
    ..writeln('date : ${pNow.toIso8601String()}');
  pLines.forEach(vBuffer.writeln);

  return vBuffer.toString();
}

/// Nom du fichier des trames : `home-tp357-<période>-aaaammjj-hhmmss.txt`.
String framesFileName(String pPeriod, DateTime pAt) {
  String two(int pValue) => pValue.toString().padLeft(2, '0');

  return 'home-tp357-$pPeriod-${pAt.year}${two(pAt.month)}${two(pAt.day)}-'
      '${two(pAt.hour)}${two(pAt.minute)}${two(pAt.second)}.txt';
}
