import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/maintenance_log.dart';
import '../logic/pellet_runs.dart';
import '../logic/reminders.dart';
import '../logic/upkeep_exchange.dart';
import '../storage/background_files.dart';
import '../storage/maintenance_log_store.dart';
import 'action_label.dart';
import 'file_pickers.dart';

/// Entretiens qui reviennent. Le service d'arrière-plan lit le même fichier et notifie ceux qui
/// sont échus.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({
    super.key,
    required this.files,
    this.clock = DateTime.now,
    this.saveFile = saveFileDialog,
    this.pickFile = pickTextFile,
  });

  final BackgroundFiles files;
  final DateTime Function() clock;
  final FileSaver saveFile;

  /// Choix du fichier d'échéances de Jalon ; remplacé par un faux dans les tests.
  final Future<String?> Function() pickFile;

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  List<Reminder>? _reminders;
  PelletRuns? _runs;
  var _log = <MaintenanceEntry>[];
  late final MaintenanceLogStore _logStore = MaintenanceLogStore(widget.files.folder);

  @override
  void initState() {
    super.initState();
    _logStore.load().then((pLog) {
      if (mounted) {
        setState(() => _log = pLog);
      }
    });
    widget.files.loadPelletRuns().then((pRuns) {
      if (mounted) {
        setState(() => _runs = pRuns);
      }
    });
    widget.files.loadReminders().then((pReminders) {
      if (mounted) {
        setState(() => _reminders = pReminders);
      }
    });
  }

  Future<void> _store(List<Reminder> pReminders) async {
    setState(() => _reminders = pReminders);
    await widget.files.saveReminders(pReminders);
  }

  /// Marque l'entretien comme fait : le rappel repart d'aujourd'hui et le carnet le retient.
  Future<void> _done(List<Reminder> pReminders, int pIndex) async {
    final vNow = widget.clock();
    _log = addMaintenance(_log, MaintenanceEntry(name: pReminders[pIndex].name, at: vNow));
    await _store([
      for (var vOther = 0; vOther < pReminders.length; vOther++)
        vOther == pIndex ? pReminders[vOther].done(vNow) : pReminders[vOther],
    ]);
    await _logStore.save(_log);
  }

  Future<void> _add() async {
    final vNew = await showDialog<Reminder>(
      context: context,
      builder: (pContext) => _ReminderDialog(now: widget.clock()),
    );
    if (vNew != null) {
      await _store([...?_reminders, vNew]);
    }
  }

  String _every(AppLocalizations pTexts, Reminder pReminder) => pReminder.byUsage
      ? pTexts.remindersEveryHours(pReminder.everyHours!)
      : pTexts.remindersEvery(pReminder.everyDays);

  String _status(AppLocalizations pTexts, Reminder pReminder) {
    if (pReminder.byUsage) {
      final vHours = pReminder.hoursLeft(_runs, widget.clock());
      if (vHours == null) {
        return pTexts.remindersHoursUnknown;
      }

      return vHours <= 0
          ? pTexts.remindersHoursLate((-vHours).round())
          : pTexts.remindersHoursIn(vHours.ceil());
    }
    final vLeft = pReminder.daysLeft(widget.clock());
    if (vLeft < 0) {
      return pTexts.remindersLate(-vLeft);
    }

    return vLeft == 0 ? pTexts.remindersToday : pTexts.remindersIn(vLeft);
  }

  /// Ajoute l'entretien d'un fichier de Jalon (ou d'Atelier) aux rappels, sans doubler ceux déjà là.
  Future<void> _importJalon(BuildContext pContext) async {
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vTexts = AppLocalizations.of(pContext);
    final vText = await widget.pickFile();
    if (vText == null || !mounted) {
      return;
    }
    final vCurrent = _reminders ?? const <Reminder>[];
    final vPlan = planUpkeepImport(vText, vCurrent, widget.clock());
    if (vPlan == null) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.remindersImportInvalid)));

      return;
    }
    if (vPlan.added.isNotEmpty) {
      await _store([...vCurrent, ...vPlan.added]);
    }
    vMessenger.showSnackBar(
      SnackBar(content: Text(vTexts.remindersImported(vPlan.added.length, vPlan.known))),
    );
  }

  Future<void> _shareJalon(BuildContext pContext, List<Reminder> pReminders) async {
    final vMessenger = ScaffoldMessenger.of(pContext);
    final vTexts = AppLocalizations.of(pContext);
    final vJson = upkeepExportJson(pReminders, widget.clock());
    final vSaved = await widget.saveFile(
      'home-entretien.json',
      Uint8List.fromList(utf8.encode(vJson)),
    );
    if (vSaved) {
      vMessenger.showSnackBar(SnackBar(content: Text(vTexts.remindersShared)));
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vReminders = _reminders;

    return Scaffold(
      appBar: AppBar(
        title: Text(vTexts.remindersTitle),
        actions: [
          IconButton(
            key: const Key('reminders-import-jalon'),
            tooltip: vTexts.remindersImportJalon,
            icon: const Icon(Icons.file_download_outlined),
            onPressed: vReminders == null ? null : () => _importJalon(pContext),
          ),
          IconButton(
            key: const Key('reminders-share-jalon'),
            tooltip: vTexts.remindersShareJalon,
            icon: const Icon(Icons.ios_share),
            onPressed: vReminders == null || vReminders.isEmpty
                ? null
                : () => _shareJalon(pContext, vReminders),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('reminder-add'),
        tooltip: vTexts.remindersAdd,
        onPressed: _add,
        child: const Icon(Icons.add),
      ),
      body: vReminders == null
          ? const Center(child: CircularProgressIndicator())
          : vReminders.isEmpty
          ? Padding(padding: const EdgeInsets.all(16), child: Text(vTexts.remindersEmpty))
          : ListView(
              children: [
                for (var vIndex = 0; vIndex < vReminders.length; vIndex++)
                  ListTile(
                    leading: Icon(
                      vReminders[vIndex].isDue(widget.clock(), pRuns: _runs)
                          ? Icons.warning_amber
                          : Icons.check_circle_outline,
                    ),
                    title: Text(vReminders[vIndex].name),
                    subtitle: Text(
                      '${_every(vTexts, vReminders[vIndex])}\n'
                      '${_status(vTexts, vReminders[vIndex])}',
                    ),
                    isThreeLine: true,
                    trailing: Wrap(
                      children: [
                        IconButton(
                          key: Key('reminder-done-$vIndex'),
                          tooltip: vTexts.remindersDone,
                          icon: const Icon(Icons.done),
                          onPressed: () => _done(vReminders, vIndex),
                        ),
                        IconButton(
                          key: Key('reminder-delete-$vIndex'),
                          tooltip: vTexts.remindersDelete,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _store([
                            for (var vOther = 0; vOther < vReminders.length; vOther++)
                              if (vOther != vIndex) vReminders[vOther],
                          ]),
                        ),
                      ],
                    ),
                  ),
                _logSection(pContext, vTexts),
              ],
            ),
    );
  }

  /// Les derniers entretiens faits, et le rythme réel de ceux faits au moins deux fois.
  Widget _logSection(BuildContext pContext, AppLocalizations pTexts) {
    final vDate = DateFormat.yMMMd(Localizations.localeOf(pContext).toString());
    final vTheme = Theme.of(pContext).textTheme;
    final vNames = {for (final vEntry in _log) vEntry.name};
    final vReal = <String, double>{
      for (final vName in vNames)
        if (actualInterval(_log, vName) case final double vDays) vName: vDays,
    };

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        key: const Key('maintenance-log'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(pTexts.remindersLog, style: vTheme.titleMedium),
          if (_log.isEmpty) Text(pTexts.remindersLogEmpty),
          for (final vEntry in _log.take(20))
            Text(pTexts.remindersLogLine(vEntry.name, vDate.format(vEntry.at))),
          for (final vEntry in vReal.entries)
            Text(
              pTexts.remindersLogReal(vEntry.key, vEntry.value.round()),
              style: vTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

class _ReminderDialog extends StatefulWidget {
  const _ReminderDialog({required this.now});

  final DateTime now;

  @override
  State<_ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<_ReminderDialog> {
  final _name = TextEditingController();
  final _days = TextEditingController();
  var _byUsage = false;

  @override
  void dispose() {
    _name.dispose();
    _days.dispose();
    super.dispose();
  }

  Reminder? _build() {
    final vDays = int.tryParse(_days.text.trim());
    if (_byUsage) {
      if (_name.text.trim().isEmpty ||
          vDays == null ||
          vDays < reminderHoursMin ||
          vDays > reminderHoursMax) {
        return null;
      }

      return Reminder.usage(name: _name.text.trim(), pHours: vDays, lastDone: widget.now);
    }
    if (_name.text.trim().isEmpty ||
        vDays == null ||
        vDays < reminderDaysMin ||
        vDays > reminderDaysMax) {
      return null;
    }

    return Reminder(name: _name.text.trim(), everyDays: vDays, lastDone: widget.now);
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);

    return AlertDialog(
      title: Text(vTexts.remindersAdd),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('reminder-name'),
            controller: _name,
            decoration: InputDecoration(labelText: vTexts.remindersName),
          ),
          SwitchListTile(
            key: const Key('reminder-usage'),
            contentPadding: EdgeInsets.zero,
            title: Text(vTexts.remindersByUsage),
            value: _byUsage,
            onChanged: (pOn) => setState(() => _byUsage = pOn),
          ),
          TextField(
            key: const Key('reminder-days'),
            controller: _days,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: _byUsage ? vTexts.remindersHours : vTexts.remindersDays,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(pContext),
          child: ActionLabel(Icons.close, vTexts.cancel),
        ),
        TextButton(
          key: const Key('reminder-save'),
          onPressed: () {
            final vReminder = _build();
            if (vReminder != null) {
              Navigator.pop(pContext, vReminder);
            }
          },
          child: ActionLabel(Icons.check, vTexts.save),
        ),
      ],
    );
  }
}
