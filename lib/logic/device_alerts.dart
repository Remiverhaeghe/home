/// Alertes des appareils de chauffage : poêle ou clim qui marche sans effet, clim injoignable,
/// stock de pellets bas. Ce sont des repères tirés des relevés, pas des diagnostics.
library;

import 'alerts.dart';
import 'pellet_runs.dart';
import 'reading.dart';

/// Un appareil qui marche depuis au moins ce temps doit avoir réchauffé la pièce de [noEffectRise].
const noEffectSpan = Duration(hours: 2);
const noEffectRise = 0.3;

/// Ce que Home sait d'un appareil de chauffage à un instant donné.
class DeviceStatus {
  const DeviceStatus({
    required this.name,
    required this.isStove,
    required this.on,
    required this.todayHours,
    this.reachable = true,
    this.roomReadings = const [],
  });

  final String name;
  final bool isStove;
  final bool on;

  /// Heures de marche aujourd'hui, pour s'assurer qu'il tourne vraiment depuis un moment.
  final double todayHours;

  /// Faux quand la clim n'a pas répondu à la dernière interrogation.
  final bool reachable;

  /// Relevés d'un capteur de la pièce chauffée ; vide quand aucun ne lui est lié.
  final List<Reading> roomReadings;
}

/// La pièce a-t-elle refusé de se réchauffer pendant [noEffectSpan] ? Il faut que l'appareil marche
/// depuis assez longtemps aujourd'hui et que les relevés couvrent presque toute la durée.
bool hasNoEffect(DeviceStatus pDevice, DateTime pNow) {
  if (!pDevice.on || pDevice.todayHours < noEffectSpan.inMinutes / 60) {
    return false;
  }
  final vWindow = [
    for (final vReading in pDevice.roomReadings)
      if (pNow.difference(vReading.at) <= noEffectSpan) vReading,
  ];
  if (vWindow.length < 2) {
    return false;
  }
  final vSpan = vWindow.last.at.difference(vWindow.first.at);
  if (vSpan < noEffectSpan - const Duration(minutes: 30)) {
    return false;
  }
  var vHigh = vWindow.first.temp;
  for (final vReading in vWindow) {
    if (vReading.temp > vHigh) {
      vHigh = vReading.temp;
    }
  }

  return vHigh - vWindow.first.temp < noEffectRise;
}

/// Alertes des appareils à l'instant [pNow].
List<SensorAlert> deviceAlerts(List<DeviceStatus> pDevices, DateTime pNow) {
  final rAlerts = <SensorAlert>[];
  for (final vDevice in pDevices) {
    if (!vDevice.isStove && !vDevice.reachable) {
      rAlerts.add(SensorAlert(sensorName: vDevice.name, kind: AlertKind.acUnreachable));
    } else if (hasNoEffect(vDevice, pNow)) {
      rAlerts.add(
        SensorAlert(
          sensorName: vDevice.name,
          kind: vDevice.isStove ? AlertKind.stoveNoEffect : AlertKind.acNoEffect,
        ),
      );
    }
  }

  return rAlerts;
}

/// Alerte de stock quand il reste moins de [lowStockDays] jours de pellets.
SensorAlert? stockAlert(PelletRuns pRuns, DateTime pNow) => pRuns.isStockLow(pNow)
    ? const SensorAlert(sensorName: 'Pellets', kind: AlertKind.stockLow)
    : null;
