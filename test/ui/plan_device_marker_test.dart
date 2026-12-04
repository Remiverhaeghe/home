import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/house_plan.dart';
import 'package:home/logic/plan_devices.dart';
import 'package:home/ui/plan_device_marker.dart';

import '../support/localized.dart';

void main() {
  const vClimPlaced = PlacedDevice(kind: PlanDeviceKind.clim, ref: 'c', floor: 0, x: 0, y: 0);

  testWidgets('la pastille d\'une clim est lue avec son nom, son type, son état et sa consigne', (
    pTester,
  ) async {
    final vHandle = pTester.ensureSemantics();
    await pTester.pumpWidget(
      localized(
        const Scaffold(
          body: PlanMarker(
            device: vClimPlaced,
            info: PlanDeviceInfo(
              kind: PlanDeviceKind.clim,
              ref: 'c',
              name: 'Salon',
              on: true,
              temp: 21,
              target: 22,
            ),
          ),
        ),
      ),
    );

    expect(
      find.bySemanticsLabel('Salon, Climatisation, En marche · 21,0 °C · consigne 22,0 °C'),
      findsOneWidget,
    );
    vHandle.dispose();
  });

  testWidgets('une pastille sans état connu dit son identifiant et que l\'état est inconnu', (
    pTester,
  ) async {
    final vHandle = pTester.ensureSemantics();
    await pTester.pumpWidget(
      localized(const Scaffold(body: PlanMarker(device: vClimPlaced, info: null))),
    );

    expect(find.bySemanticsLabel('c, État inconnu'), findsOneWidget);
    vHandle.dispose();
  });
}
