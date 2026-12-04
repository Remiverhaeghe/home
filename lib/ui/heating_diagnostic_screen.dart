import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/alerts.dart';
import '../logic/device_alerts.dart';
import '../logic/house.dart';
import '../logic/reading.dart';
import '../state/ac_controller.dart';
import '../state/device_statuses.dart';
import '../state/house_controller.dart';
import '../state/pellet_controller.dart';
import '../state/sensors_controller.dart';
import 'units_scope.dart';

/// Diagnostic en un écran : chaque capteur et chaque appareil de chauffage avec son état, et les
/// alertes d'appareils en cours.
class HeatingDiagnosticScreen extends StatelessWidget {
  const HeatingDiagnosticScreen({
    super.key,
    required this.sensors,
    required this.ac,
    this.pellet,
    this.house,
    this.watched,
    this.clock = DateTime.now,
  });

  final SensorsController sensors;
  final AcController ac;
  final PelletController? pellet;
  final HouseController? house;

  /// Capteurs suivis en arrière-plan, seuls à pouvoir être dits muets ; null : tous.
  final Set<String>? watched;
  final DateTime Function() clock;

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.diagTitle)),
      body: ListenableBuilder(
        listenable: Listenable.merge([sensors, ac, ?pellet, ?house]),
        builder: (pContext, _) {
          final vNow = clock();
          final vSensorAlerts = evaluateAlerts(sensors.sensors, vNow, pWatched: watched);
          final vDevices = deviceStatuses(
            pAc: ac,
            pPellet: pellet,
            pSensors: sensors.sensors,
            pHouse: house?.house ?? const House(),
            pNow: vNow,
          );
          final vDeviceAlerts = deviceAlerts(vDevices, vNow);
          final vStock = pellet?.stove == null ? null : stockAlert(pellet!.runs, vNow);

          String sensorState(Sensor pSensor) {
            final vLast = pSensor.last;
            if (vLast == null) {
              return vTexts.diagSensorNever;
            }
            bool has(AlertKind pKind) => vSensorAlerts.any(
              (pAlert) => pAlert.sensorName == pSensor.name && pAlert.kind == pKind,
            );
            if (has(AlertKind.silent)) {
              return vTexts.diagSensorSilent(vNow.difference(vLast.at).inMinutes);
            }
            if (has(AlertKind.stuck)) {
              return vTexts.diagSensorStuck;
            }

            return vTexts.diagSensorOk(vNow.difference(vLast.at).inMinutes);
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(vTexts.diagSensors, style: vTheme.titleMedium),
              if (sensors.sensors.isEmpty) Text(vTexts.diagNoSensor),
              for (final vSensor in sensors.sensors)
                ListTile(
                  key: Key('diag-sensor-${vSensor.name}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(vSensor.title),
                  subtitle: Text(sensorState(vSensor)),
                ),
              const SizedBox(height: 16),
              Text(vTexts.diagDevices, style: vTheme.titleMedium),
              if (vDevices.isEmpty) Text(vTexts.diagNoDevice),
              for (final vDevice in vDevices)
                ListTile(
                  key: Key('diag-device-${vDevice.name}'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(vDevice.name),
                  subtitle: Text(
                    !vDevice.isStove && !vDevice.reachable
                        ? vTexts.diagDeviceUnreachable
                        : vDevice.on
                        ? vTexts.diagDeviceOn
                        : vTexts.diagDeviceOff,
                  ),
                ),
              const SizedBox(height: 16),
              Text(vTexts.diagAlerts, style: vTheme.titleMedium),
              if (vDeviceAlerts.isEmpty && vStock == null) Text(vTexts.diagAlertsNone),
              for (final vAlert in [...vDeviceAlerts, ?vStock])
                Text(
                  alertSummary([vAlert], pUnits: UnitsScope.of(pContext)),
                  key: Key('diag-alert-${vAlert.key}'),
                ),
            ],
          );
        },
      ),
    );
  }
}
