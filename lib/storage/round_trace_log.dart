import 'dart:io';

import '../logic/round_trace.dart';

/// Fichier `tours-bluetooth.txt` du dossier privé : le service ajoute une ligne par tour, et le
/// fichier n'est réécrit pour être raccourci que lorsqu'il devient trop gros. Ne doit jamais gêner
/// un tour : une erreur d'écriture est ignorée.
class FileRoundTraceLog {
  FileRoundTraceLog(Directory pFolder) : _file = File('${pFolder.path}/$roundTraceName');

  static const _trimBytes = 250000;

  final File _file;

  Future<void> record(RoundTrace pTrace) async {
    try {
      await _file.writeAsString('${roundTraceLine(pTrace)}\n', mode: FileMode.append, flush: true);
      if (await _file.length() > _trimBytes) {
        final vLines = await _file.readAsLines();
        if (vLines.length > maxRoundTraceLines) {
          final vKept = vLines.sublist(vLines.length - maxRoundTraceLines);
          await _file.writeAsString('${vKept.join('\n')}\n', flush: true);
        }
      }
    } on Object {
      // La trace est un confort : elle ne doit jamais faire échouer un tour
    }
  }

  Future<List<RoundTrace>> read() async {
    try {
      return parseRoundTrace(await _file.readAsString());
    } on Object {
      return const [];
    }
  }
}
