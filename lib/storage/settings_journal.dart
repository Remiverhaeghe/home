import 'dart:io';

import '../logic/automations.dart';
import '../logic/detail_log.dart';
import '../logic/error_log.dart';
import '../logic/house_calendar.dart';
import '../logic/journal_filter.dart';
import '../logic/rooms_file.dart';
import '../logic/settings_kind.dart';
import '../logic/vacation.dart';
import 'plan_store.dart';
import '../logic/fire_and_log.dart';

/// Les réglages qui diffèrent entre [pBefore] et [pAfter]. Les coups de chaud ne comptent pas : ils
/// se déclenchent d'eux-mêmes, ce ne sont pas des réglages.
List<SettingKind> settingChanges(PlanSettings pBefore, PlanSettings pAfter) => [
  if (roomsJson(pBefore.rooms) != roomsJson(pAfter.rooms)) SettingKind.rooms,
  if (autoRulesJson(pBefore.rules) != autoRulesJson(pAfter.rules)) SettingKind.rules,
  if (_vacation(pBefore) != _vacation(pAfter)) SettingKind.vacation,
  if (calendarJson(pBefore.calendar) != calendarJson(pAfter.calendar)) SettingKind.calendar,
  if (pBefore.stoveColdBelow != pAfter.stoveColdBelow) SettingKind.stoveColdBelow,
  if (pBefore.humidityAlertAt != pAfter.humidityAlertAt) SettingKind.humidityAlertAt,
];

String? _vacation(PlanSettings pSettings) {
  final vVacation = pSettings.vacation;

  return vVacation == null ? null : vacationJson(vVacation);
}

/// Journal des réglages changés : quoi et quand, sans les valeurs. Gardé sur le téléphone, il sert
/// à comprendre « pourquoi la clim ne fait plus ça ».
abstract class SettingsJournal {
  Future<void> add(SettingKind pKind);

  /// Les plus récentes d'abord.
  Future<List<JournalEntry>> entries();

  Future<void> clear();
}

class MemorySettingsJournal implements SettingsJournal {
  MemorySettingsJournal({DateTime Function()? pNow}) : _now = pNow ?? DateTime.now;

  final DateTime Function() _now;
  var _text = '';

  @override
  Future<void> add(SettingKind pKind) async {
    final vLine = detailEntry(_now(), settingsTopic, pKind.name);
    _text = trimLog(_text.isEmpty ? vLine : '$_text\n$vLine', pMax: maxSettingsLines);
  }

  @override
  Future<List<JournalEntry>> entries() async => parseJournal(_text).reversed.toList();

  @override
  Future<void> clear() async => _text = '';
}

/// Fichier `journal-reglages.txt` dans le dossier privé de l'appli.
class FileSettingsJournal implements SettingsJournal {
  FileSettingsJournal(Directory pFolder, {DateTime Function()? pNow})
    : _file = File('${pFolder.path}/journal-reglages.txt'),
      _now = pNow ?? DateTime.now;

  final File _file;
  final DateTime Function() _now;
  Future<void> _queue = Future<void>.value();

  Future<String> _read() async => await _file.exists() ? _file.readAsString() : '';

  @override
  Future<void> add(SettingKind pKind) {
    final vLine = detailEntry(_now(), settingsTopic, pKind.name);
    _queue = _queue.then((_) async {
      try {
        final vOld = await _read();
        await _file.writeAsString(
          trimLog(vOld.isEmpty ? vLine : '$vOld\n$vLine', pMax: maxSettingsLines),
          flush: true,
        );
      } on Object catch (pError, pStack) {
        noteQuietFailure('journal des réglages', pError, pStack);
        // Le journal ne doit jamais empêcher d'enregistrer un réglage
      }
    });

    return _queue;
  }

  @override
  Future<List<JournalEntry>> entries() async {
    await _queue;

    return parseJournal(await _read()).reversed.toList();
  }

  @override
  Future<void> clear() async {
    await _queue;
    if (await _file.exists()) {
      await _file.delete();
    }
  }
}
