import 'dart:io';

/// Écritures en cours, par fichier : la suivante attend la fin de la précédente.
final Map<String, Future<void>> _queues = {};

/// Écrit [pText] dans [pFile] sans jamais laisser un fichier à moitié écrit : un fichier
/// temporaire voisin, puis un renommage. Deux écritures du même fichier lancées ensemble
/// passent l'une après l'autre, sinon elles se disputaient le fichier temporaire et la seconde
/// échouait au renommage.
Future<void> writeAtomically(File pFile, String pText) {
  final vBefore = _queues[pFile.path] ?? Future<void>.value();
  final rWritten = vBefore.catchError((Object _) {}).then((_) async {
    final vTemp = File('${pFile.path}.tmp');
    await vTemp.writeAsString(pText, flush: true);
    await vTemp.rename(pFile.path);
  });
  _queues[pFile.path] = rWritten;
  // Le suivi du fichier se vide quand plus rien n'attend, pour ne pas grossir sans fin.
  rWritten.then<void>((_) => null, onError: (Object _) {}).whenComplete(() {
    if (identical(_queues[pFile.path], rWritten)) {
      _queues.remove(pFile.path);
    }
  });

  return rWritten;
}
