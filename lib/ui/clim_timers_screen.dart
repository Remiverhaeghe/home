import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/ac_units.dart';
import '../logic/clim_timers.dart';
import '../storage/clim_timer_store.dart';
import 'clim_timer_dialog.dart';
import 'schedule_screen.dart';
import 'expandable_text.dart';

/// Programmations horaires d'une clim : marche (dans n'importe quel mode) ou arrêt, à heure fixe.
class ClimTimersScreen extends StatefulWidget {
  const ClimTimersScreen({
    super.key,
    required this.store,
    required this.unit,
    this.chooseStart = chooseTime,
  });

  final ClimTimerStore store;
  final AcUnit unit;
  final TimeChooser chooseStart;

  @override
  State<ClimTimersScreen> createState() => _ClimTimersScreenState();
}

class _ClimTimersScreenState extends State<ClimTimersScreen> {
  List<ClimTimer> _all = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final vAll = await widget.store.load();
    if (mounted) {
      setState(() {
        _all = vAll;
        _loaded = true;
      });
    }
  }

  List<ClimTimer> get _mine {
    final vMine = _all.where((pTimer) => pTimer.host == widget.unit.host).toList();
    vMine.sort((pA, pB) => pA.minute.compareTo(pB.minute));

    return vMine;
  }

  Future<void> _edit(ClimTimer? pOld) async {
    final vNew = await editClimTimer(
      context,
      pHost: widget.unit.host,
      pInitial: pOld,
      pChooseTime: widget.chooseStart,
    );
    if (vNew == null) {
      return;
    }
    final vAll = [
      for (final vTimer in _all)
        if (!identical(vTimer, pOld)) vTimer,
      vNew,
    ];
    await _save(vAll);
  }

  Future<void> _save(List<ClimTimer> pAll) async {
    await widget.store.save(pAll);
    if (mounted) {
      setState(() => _all = pAll);
    }
  }

  String _describe(AppLocalizations pTexts, String pLocale, ClimTimer pTimer) {
    final vFormat = DateFormat.E(pLocale);
    final vDays = pTimer.weekdays.length == 7
        ? pTexts.scheduleEveryDay
        : ([
            ...pTimer.weekdays,
          ]..sort()).map((pDay) => vFormat.format(DateTime(2024, 1, pDay))).join(' ');
    final vAction = !pTimer.on
        ? pTexts.timerOff
        : [
            timerModeLabel(pTexts, pTimer.mode!),
            if (pTimer.setpoint != null) pTexts.timerSetpoint(pTimer.setpoint!.toStringAsFixed(1)),
          ].join(' ');

    return '$vDays · $vAction';
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vMine = _mine;

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.timersTitle(widget.unit.name))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(null),
        icon: const Icon(Icons.add),
        label: Text(vTexts.timerAdd),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ExpandableText(vTexts.timersNote, style: Theme.of(pContext).textTheme.bodySmall),
                if (vMine.isEmpty) Text(vTexts.timersEmpty),
                for (final vTimer in vMine)
                  ListTile(
                    leading: const Icon(Icons.alarm),
                    title: Text(vTimer.timeLabel),
                    subtitle: Text(_describe(vTexts, vLocale, vTimer)),
                    onTap: () => _edit(vTimer),
                    trailing: IconButton(
                      tooltip: vTexts.timerDelete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _save([
                        for (final vOther in _all)
                          if (!identical(vOther, vTimer)) vOther,
                      ]),
                    ),
                  ),
              ],
            ),
    );
  }
}
