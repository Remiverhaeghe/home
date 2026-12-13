import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/clim_timers.dart';
import '../logic/daikin.dart';
import 'action_label.dart';
import 'schedule_screen.dart';

String timerModeLabel(AppLocalizations pTexts, DaikinMode pMode) => switch (pMode) {
  DaikinMode.auto => pTexts.acModeAuto,
  DaikinMode.cool => pTexts.acModeCool,
  DaikinMode.heat => pTexts.acModeHeat,
  DaikinMode.dry => pTexts.acModeDry,
  DaikinMode.fan => pTexts.acModeFan,
};

/// Saisie d'une programmation : jours, heure, marche ou arrêt, mode et consigne. Renvoie la
/// programmation, ou null si l'utilisateur renonce.
Future<ClimTimer?> editClimTimer(
  BuildContext pContext, {
  required String pHost,
  ClimTimer? pInitial,
  TimeChooser pChooseTime = chooseTime,
}) => showModalBottomSheet<ClimTimer>(
  context: pContext,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _TimerForm(host: pHost, initial: pInitial, chooseStart: pChooseTime),
);

class _TimerForm extends StatefulWidget {
  const _TimerForm({required this.host, required this.initial, required this.chooseStart});

  final String host;
  final ClimTimer? initial;
  final TimeChooser chooseStart;

  @override
  State<_TimerForm> createState() => _TimerFormState();
}

class _TimerFormState extends State<_TimerForm> {
  late Set<int> _days = {...?widget.initial?.weekdays};
  late int _minute = widget.initial?.minute ?? 6 * 60 + 30;
  late bool _on = widget.initial?.on ?? true;
  late DaikinMode _mode = widget.initial?.mode ?? DaikinMode.heat;
  late double _setpoint = widget.initial?.setpoint ?? 21;

  Future<void> _pickTime() async {
    final vPicked = await widget.chooseStart(
      context,
      TimeOfDay(hour: _minute ~/ 60, minute: _minute % 60),
    );
    if (vPicked != null) {
      setState(() => _minute = vPicked.hour * 60 + vPicked.minute);
    }
  }

  ClimTimer? get _result => ClimTimer(
    host: widget.host,
    weekdays: _days,
    minute: _minute,
    on: _on,
    mode: _on ? _mode : null,
    setpoint: _on && timerModeHasSetpoint(_mode) ? _setpoint : null,
  ).normalized();

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vFormat = DateFormat.E(vLocale);
    final vTime =
        '${(_minute ~/ 60).toString().padLeft(2, '0')}:'
        '${(_minute % 60).toString().padLeft(2, '0')}';

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(pContext).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              children: [
                for (var vDay = 1; vDay <= 7; vDay++)
                  FilterChip(
                    // Le 1er janvier 2024 est un lundi.
                    label: Text(vFormat.format(DateTime(2024, 1, vDay))),
                    selected: _days.contains(vDay),
                    onSelected: (pOn) => setState(() {
                      _days = {..._days};
                      pOn ? _days.add(vDay) : _days.remove(vDay);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Icons.schedule),
              label: Text(vTime),
            ),
            const SizedBox(height: 8),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: true, label: Text(vTexts.timerOn)),
                ButtonSegment(value: false, label: Text(vTexts.timerOff)),
              ],
              selected: {_on},
              onSelectionChanged: (pValue) => setState(() => _on = pValue.first),
            ),
            if (_on) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final vMode in DaikinMode.values)
                    ChoiceChip(
                      label: Text(timerModeLabel(vTexts, vMode)),
                      selected: _mode == vMode,
                      onSelected: (_) => setState(() => _mode = vMode),
                    ),
                ],
              ),
              if (timerModeHasSetpoint(_mode))
                Row(
                  children: [
                    IconButton(
                      tooltip: vTexts.timerLower,
                      icon: const Icon(Icons.remove),
                      onPressed: () => setState(
                        () =>
                            _setpoint = (_setpoint - 0.5).clamp(timerSetpointMin, timerSetpointMax),
                      ),
                    ),
                    Text(vTexts.timerSetpoint(_setpoint.toStringAsFixed(1))),
                    IconButton(
                      tooltip: vTexts.timerRaise,
                      icon: const Icon(Icons.add),
                      onPressed: () => setState(
                        () =>
                            _setpoint = (_setpoint + 0.5).clamp(timerSetpointMin, timerSetpointMax),
                      ),
                    ),
                  ],
                ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: _result == null ? null : () => Navigator.pop(pContext, _result),
                child: ActionLabel(Icons.check, vTexts.timerSave),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
