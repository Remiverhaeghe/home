import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/ac_units.dart';
import '../logic/daikin.dart';
import '../logic/units.dart';
import 'dashboard_title.dart';
import 'units_scope.dart';

/// Les climatisations d'un coup d'œil : allumée avec sa consigne, éteinte, ou sans réponse.
class DashboardAcBlock extends StatelessWidget {
  const DashboardAcBlock({super.key, required this.units, required this.controls});

  final List<AcUnit> units;

  /// Dernier réglage lu de chaque clim, par adresse ; absent ou null quand elle n'a pas répondu.
  final Map<String, DaikinControl?> controls;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vUnits = UnitsScope.of(pContext);

    return Card(
      key: const Key('dash-ac'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DashboardTitle(icon: Icons.ac_unit, text: vTexts.dashAcTitle),
            const SizedBox(height: 8),
            if (units.isEmpty) Text(vTexts.dashAcNone),
            for (final vUnit in units) _line(vTexts, vUnits, vUnit, controls[vUnit.host]),
          ],
        ),
      ),
    );
  }

  Widget _line(AppLocalizations pTexts, Units pUnits, AcUnit pUnit, DaikinControl? pControl) {
    final vSetpoint = double.tryParse(pControl?.setpoint ?? '');
    final vText = pControl == null
        ? pTexts.dashAcUnknown(pUnit.name)
        : pControl.power
        ? pTexts.dashAcOn(
            pUnit.name,
            vSetpoint == null ? pControl.setpoint : pUnits.temp(vSetpoint),
          )
        : pTexts.dashAcOff(pUnit.name);

    return Text(vText, key: Key('dash-ac-${pUnit.host}'));
  }
}
