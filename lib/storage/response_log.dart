import 'dart:io';

import '../logic/response_times.dart';

/// Note le temps de réponse de chaque requête vers un appareil de la maison. Ne doit jamais gêner
/// la requête : une erreur d'écriture est ignorée.
abstract interface class ResponseLog {
  /// [pMilliseconds] vaut null quand la requête a échoué.
  Future<void> record(String pHost, int? pMilliseconds);

  Future<List<ResponseSample>> read();
}

class MemoryResponseLog implements ResponseLog {
  MemoryResponseLog({DateTime Function()? pNow}) : _now = pNow ?? DateTime.now;

  final DateTime Function() _now;
  final samples = <ResponseSample>[];

  @override
  Future<void> record(String pHost, int? pMilliseconds) async =>
      samples.add(ResponseSample(at: _now(), host: pHost, milliseconds: pMilliseconds));

  @override
  Future<List<ResponseSample>> read() async => List.of(samples);
}

/// Fichier `temps-reponse.txt` du dossier privé : on ajoute une ligne, et on ne réécrit le fichier
/// pour le raccourcir que lorsqu'il devient trop gros.
class FileResponseLog implements ResponseLog {
  FileResponseLog(Directory pFolder, {DateTime Function()? pNow})
    : _file = File('${pFolder.path}/$responseLogName'),
      _now = pNow ?? DateTime.now;

  static const _trimBytes = 100000;

  final File _file;
  final DateTime Function() _now;
  Future<void> _queue = Future<void>.value();

  @override
  Future<void> record(String pHost, int? pMilliseconds) {
    final vWrite = _queue.then((_) => _append(pHost, pMilliseconds));
    _queue = vWrite;

    return vWrite;
  }

  Future<void> _append(String pHost, int? pMilliseconds) async {
    try {
      await _file.writeAsString(
        '${responseLine(_now(), pHost, pMilliseconds)}\n',
        mode: FileMode.append,
        flush: true,
      );
      // Une ligne fait une quarantaine d'octets : on ne relit le fichier que s'il est trop gros
      if (await _file.length() > _trimBytes) {
        final vLines = await _file.readAsLines();
        if (vLines.length > maxResponseLines) {
          final vKept = vLines.sublist(vLines.length - maxResponseLines);
          await _file.writeAsString('${vKept.join('\n')}\n', flush: true);
        }
      }
    } on Object {
      // Le temps de réponse est un confort : il ne doit jamais faire échouer la requête
    }
  }

  @override
  Future<List<ResponseSample>> read() async {
    try {
      return parseResponses(await _file.readAsString());
    } on Object {
      return const [];
    }
  }
}
