import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'action_label.dart';

/// Choix d'une heure par deux roues (heures et minutes, par pas de cinq), à la place du cadran
/// d'horloge : on fait défiler au doigt, sans viser une aiguille. Renvoie null si on renonce.
Future<TimeOfDay?> chooseTimeWheel(BuildContext pContext, TimeOfDay pInitial) =>
    showModalBottomSheet<TimeOfDay>(
      context: pContext,
      showDragHandle: true,
      builder: (_) => _TimeSheet(initial: pInitial),
    );

class _TimeSheet extends StatefulWidget {
  const _TimeSheet({required this.initial});

  final TimeOfDay initial;

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late var _picked = TimeOfDay(
    hour: widget.initial.hour,
    minute: widget.initial.minute - widget.initial.minute % 5,
  );

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 180,
              child: CupertinoTheme(
                data: CupertinoThemeData(
                  brightness: vTheme.brightness,
                  textTheme: CupertinoTextThemeData(
                    dateTimePickerTextStyle: TextStyle(
                      fontSize: 26,
                      color: vTheme.colorScheme.onSurface,
                    ),
                  ),
                ),
                child: CupertinoDatePicker(
                  key: const Key('time-wheel'),
                  mode: CupertinoDatePickerMode.time,
                  use24hFormat: true,
                  minuteInterval: 5,
                  initialDateTime: DateTime(2024, 1, 1, _picked.hour, _picked.minute),
                  onDateTimeChanged: (pTime) =>
                      _picked = TimeOfDay(hour: pTime.hour, minute: pTime.minute),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: TextButton(
                    onPressed: () => Navigator.pop(pContext),
                    child: ActionLabel(Icons.close, vTexts.cancel),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: FilledButton(
                    key: const Key('time-confirm'),
                    onPressed: () => Navigator.pop(pContext, _picked),
                    child: ActionLabel(Icons.check, vTexts.timeChooseConfirm),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
