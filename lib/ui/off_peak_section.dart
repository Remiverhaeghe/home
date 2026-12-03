import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/off_peak.dart';
import '../state/plan_controller.dart';
import 'pellet_plan_section.dart';

/// Heures creuses du contrat : le plan finit de chauffer dedans quand la plage de confort suit.
class OffPeakSection extends StatelessWidget {
  const OffPeakSection({super.key, required this.plan, this.pickTime = pickStopTime});

  final PlanController plan;
  final TimePicker pickTime;

  static TimeOfDay _time(int pMinute) => TimeOfDay(hour: pMinute ~/ 60, minute: pMinute % 60);

  Future<void> _edit(BuildContext pContext, {required bool pStart}) async {
    final vCurrent = plan.offPeak ?? OffPeak.common;
    final vPicked = await pickTime(
      pContext,
      _time(pStart ? vCurrent.startMinute : vCurrent.endMinute),
    );
    if (vPicked == null) {
      return;
    }
    final vMinute = vPicked.hour * 60 + vPicked.minute;
    final vNext = OffPeak(
      startMinute: pStart ? vMinute : vCurrent.startMinute,
      endMinute: pStart ? vCurrent.endMinute : vMinute,
    );
    if (vNext.isValid) {
      await plan.setOffPeak(vNext);
    }
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vValue = plan.offPeak;
    final vLocale = MaterialLocalizations.of(pContext);
    String format(int pMinute) =>
        vLocale.formatTimeOfDay(_time(pMinute), alwaysUse24HourFormat: true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vTexts.offPeakTitle, style: Theme.of(pContext).textTheme.titleMedium),
        SwitchListTile(
          key: const Key('off-peak-switch'),
          contentPadding: EdgeInsets.zero,
          title: Text(vTexts.offPeakHint),
          value: vValue != null,
          onChanged: (pOn) => plan.setOffPeak(pOn ? OffPeak.common : null),
        ),
        if (vValue != null)
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                key: const Key('off-peak-start'),
                onPressed: () => _edit(pContext, pStart: true),
                child: Text(vTexts.offPeakFrom(format(vValue.startMinute))),
              ),
              OutlinedButton(
                key: const Key('off-peak-end'),
                onPressed: () => _edit(pContext, pStart: false),
                child: Text(vTexts.offPeakTo(format(vValue.endMinute))),
              ),
            ],
          ),
      ],
    );
  }
}
