import 'dart:convert';
import 'dart:io';

import '../logic/ac_units.dart';
import '../logic/detail_log.dart';
import '../logic/error_log.dart';
import '../logic/house.dart';
import '../logic/log_labels.dart';

/// Journal détaillé, activable : l'appli écrit le fichier d'activation, le service d'arrière-plan
/// le lit à chaque tour. Désactivé, [note] ne fait rien.
abstract class DetailLog {
  Future<bool> isOn();

  Future<void> setOn({required bool pOn});

  /// Active le journal à la première utilisation de cette version, une seule fois : il sert à
  /// savoir ce que l'appli tente. Ensuite, le choix de l'utilisateur est respecté.
  Future<void> enableOnce();

  /// Ajoute une ligne si le journal est activé.
  Future<void> note(String pTopic, String pMessage);

  Future<String> read();

  Future<void> clear();
}

class MemoryDetailLog implements DetailLog {
  MemoryDetailLog({DateTime Function()? pNow, this.on = false}) : _now = pNow ?? DateTime.now;

  final DateTime Function() _now;
  var on = false;
  var text = '';

  @override
  Future<bool> isOn() async => on;

  @override
  Future<void> setOn({required bool pOn}) async => on = pOn;

  @override
  Future<void> note(String pTopic, String pMessage) async {
    if (!on) {
      return;
    }
    final vLine = detailEntry(_now(), pTopic, pMessage);
    text = trimLog(appendDetail(text, vLine), pMax: maxDetailLines);
  }

  var enabledOnce = 0;

  @override
  Future<void> enableOnce() async {
    enabledOnce++;
    on = true;
  }

  @override
  Future<String> read() async => text;

  @override
  Future<void> clear() async => text = '';
}

/// Fichiers `journal-detail.txt` et `journal-detail-actif` dans le dossier privé de l'appli.
class FileDetailLog implements DetailLog {
  FileDetailLog(Directory pFolder, {DateTime Function()? pNow})
    : _folder = pFolder,
      _file = File('${pFolder.path}/journal-detail.txt'),
      _flag = File('${pFolder.path}/journal-detail-actif'),
      _initialised = File('${pFolder.path}/journal-detail-initialise'),
      _now = pNow ?? DateTime.now;

  final Directory _folder;
  final File _file;
  final File _flag;
  final File _initialised;
  final DateTime Function() _now;

  /// Les notes s'écrivent l'une après l'autre : relire puis réécrire le fichier en même temps
  /// perdrait des lignes.
  Future<void> _queue = Future<void>.value();

  @override
  Future<bool> isOn() => _flag.exists();

  @override
  Future<void> setOn({required bool pOn}) async {
    if (pOn) {
      await _flag.writeAsString('1', flush: true);
    } else if (await _flag.exists()) {
      await _flag.delete();
    }
  }

  @override
  Future<void> enableOnce() async {
    try {
      if (!await _initialised.exists()) {
        await setOn(pOn: true);
        await _initialised.writeAsString('1', flush: true);
      }
    } on Object {
      // Le journal ne doit jamais gêner le démarrage
    }
  }

  @override
  Future<void> note(String pTopic, String pMessage) {
    final vWrite = _queue.then((_) => _write(pTopic, pMessage));
    _queue = vWrite;

    return vWrite;
  }

  LogLabels? _labels;
  DateTime? _labelsAt;

  /// Lieux des capteurs et des clims, relus au plus une fois par minute : le service d'arrière-plan
  /// écrit dans le même dossier que l'appli et n'a pas d'autre accès à la maison.
  Future<LogLabels> _labelsNow() async {
    final vCached = _labels;
    final vAt = _labelsAt;
    if (vCached != null && vAt != null && _now().difference(vAt) < const Duration(minutes: 1)) {
      return vCached;
    }
    try {
      final vHouseFile = File('${_folder.path}/maison.json');
      final vUnitsFile = File('${_folder.path}/climatisations.json');
      _labels = buildLogLabels(
        await vHouseFile.exists() ? parseHouse(await vHouseFile.readAsString()) : const House(),
        await vUnitsFile.exists() ? parseAcUnits(await vUnitsFile.readAsString()) : const [],
      );
    } on Object {
      _labels = const LogLabels();
    }
    _labelsAt = _now();

    return _labels!;
  }

  Future<void> _write(String pTopic, String pMessage) async {
    try {
      if (!await isOn()) {
        return;
      }
      final vOld = await read();
      final vLabels = await _labelsNow();
      final vLine = detailEntry(_now(), vLabels.decorate(pTopic), vLabels.decorate(pMessage));
      await _file.writeAsString(
        trimLog(appendDetail(vOld, vLine), pMax: maxDetailLines),
        flush: true,
      );
    } on Object {
      // Le journal ne doit jamais gêner ce qu'il décrit
    }
  }

  @override
  Future<String> read() async => await _file.exists()
      ? utf8.decode(await _file.readAsBytes(), allowMalformed: true)
      : '';

  @override
  Future<void> clear() async {
    if (await _file.exists()) {
      await _file.delete();
    }
  }
}
