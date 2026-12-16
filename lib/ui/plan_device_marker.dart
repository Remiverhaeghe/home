import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/house_plan.dart';
import '../logic/plan_devices.dart';
import '../logic/relay.dart';
import 'temp_origin_text.dart';
import 'units_scope.dart';

/// Côté d'une pastille d'appareil sur le plan, en pixels (indépendant de l'échelle du plan).
const planMarkerSize = 34.0;

IconData planDeviceIcon(PlanDeviceInfo? pInfo, PlanDeviceKind pKind) => switch (pKind) {
  PlanDeviceKind.sensor => Icons.thermostat,
  PlanDeviceKind.clim || PlanDeviceKind.onecta => Icons.ac_unit,
  PlanDeviceKind.stove => Icons.local_fire_department_outlined,
  PlanDeviceKind.relay => switch (pInfo?.relayKind) {
    RelayKind.velux => Icons.window_outlined,
    RelayKind.garage => Icons.garage_outlined,
    _ => Icons.power_settings_new,
  },
};

String planKindName(AppLocalizations pTexts, PlanDeviceInfo pInfo) => switch (pInfo.kind) {
  PlanDeviceKind.sensor => pTexts.housePlanKindSensor,
  PlanDeviceKind.clim || PlanDeviceKind.onecta => pTexts.housePlanKindClim,
  PlanDeviceKind.stove => pTexts.housePlanKindStove,
  PlanDeviceKind.relay => switch (pInfo.relayKind) {
    RelayKind.velux => pTexts.housePlanKindVelux,
    RelayKind.garage => pTexts.housePlanKindGarage,
    _ => pTexts.housePlanKindButton,
  },
};

/// Phrase d'état d'un appareil : mesures pour un capteur, marche et consigne pour un chauffage. La
/// température dit d'où elle vient et de quand elle date (« 20,5 °C (TP357S · il y a 4 min) »).
String planDeviceLine(BuildContext pContext, PlanDeviceInfo pInfo, {DateTime? pNow}) {
  final vTexts = AppLocalizations.of(pContext);
  final vUnits = UnitsScope.of(pContext);
  final vOrigin = tempOriginText(vTexts, pInfo, pNow ?? DateTime.now());
  final vParts = <String>[
    if (pInfo.on != null) pInfo.on! ? vTexts.housePlanOn : vTexts.housePlanOff,
    if (pInfo.temp != null)
      vOrigin == null ? vUnits.temp(pInfo.temp!) : '${vUnits.temp(pInfo.temp!)} ($vOrigin)',
    if (pInfo.humidity != null) '${pInfo.humidity!.round()} %',
    if (pInfo.target != null) vTexts.housePlanTarget(vUnits.temp(pInfo.target!)),
  ];

  return vParts.isEmpty ? vTexts.housePlanUnknown : vParts.join(' · ');
}

/// Pastille d'un appareil : icône ronde, accentuée quand il fonctionne, avec sa température.
class PlanMarker extends StatelessWidget {
  const PlanMarker({super.key, required this.device, required this.info, this.moving = false});

  final PlacedDevice device;
  final PlanDeviceInfo? info;
  final bool moving;

  @override
  Widget build(BuildContext pContext) {
    final vScheme = Theme.of(pContext).colorScheme;
    final vTexts = AppLocalizations.of(pContext);
    final vOn = info?.on ?? false;
    final vMissing = info == null;
    final vLabel = vMissing
        ? '${device.ref}, ${vTexts.housePlanUnknown}'
        : '${info!.name}, ${planKindName(vTexts, info!)}, ${planDeviceLine(pContext, info!)}';

    return Semantics(
      label: vLabel,
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: vMissing
                ? vScheme.surfaceContainerHighest
                : (vOn ? vScheme.primary : vScheme.secondaryContainer),
            border: Border.all(
              color: moving ? vScheme.tertiary : vScheme.outline,
              width: moving ? 3 : 1,
            ),
          ),
          child: Icon(
            planDeviceIcon(info, device.kind),
            size: 20,
            color: vMissing
                ? vScheme.outline
                : (vOn ? vScheme.onPrimary : vScheme.onSecondaryContainer),
          ),
        ),
      ),
    );
  }
}
