/// Écart entre la sonde d'une clim et le capteur de sa pièce : la sonde d'une clim est souvent près
/// du plafond, elle lit plus chaud que la pièce et coupe trop tôt. Montrer l'écart explique une
/// pièce qui n'atteint pas sa consigne.
library;

import 'house_plan.dart';
import 'plan_devices.dart';

/// Écart en °C à partir duquel on le signale.
const probeGapThreshold = 3.0;

class ProbeGap {
  const ProbeGap({
    required this.ref,
    required this.name,
    required this.room,
    required this.probe,
    required this.sensor,
  });

  final String ref;
  final String name;
  final String room;

  /// Température lue par la sonde de la clim, et par le capteur de la pièce.
  final double probe;
  final double sensor;

  /// Positif : la sonde lit plus chaud que la pièce.
  double get gap => probe - sensor;
}

/// Écarts des clims allumées dont la sonde et le capteur de la pièce diffèrent d'au moins
/// [pThreshold] °C. Le capteur de la pièce est la moyenne de ses capteurs ; une clim sans pièce ou
/// sans mesure n'a pas d'écart.
List<ProbeGap> probeGaps(List<PlanDeviceInfo> pInfos, {double pThreshold = probeGapThreshold}) {
  final vByRoom = <String, List<double>>{};
  for (final vInfo in pInfos) {
    if (vInfo.kind == PlanDeviceKind.sensor && vInfo.room != null && vInfo.temp != null) {
      vByRoom.putIfAbsent(vInfo.room!, () => []).add(vInfo.temp!);
    }
  }
  final rGaps = <ProbeGap>[];
  for (final vInfo in pInfos) {
    final vTemps = vByRoom[vInfo.room];
    if (vInfo.kind != PlanDeviceKind.clim ||
        vInfo.on != true ||
        vInfo.temp == null ||
        vTemps == null) {
      continue;
    }
    final vGap = ProbeGap(
      ref: vInfo.ref,
      name: vInfo.name,
      room: vInfo.room!,
      probe: vInfo.temp!,
      sensor: vTemps.reduce((pA, pB) => pA + pB) / vTemps.length,
    );
    if (vGap.gap.abs() >= pThreshold) {
      rGaps.add(vGap);
    }
  }

  return rGaps;
}
