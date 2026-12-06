import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/plan_badges.dart';

void main() {
  SensorAlert alert(String pSensor, AlertKind pKind) =>
      SensorAlert(sensorName: pSensor, kind: pKind, value: 1);

  const vRooms = {'cave-1': 'cave', 'salon-1': 'salon', 'salon-2': 'salon', 'dehors': 'jardin'};
  const vPlan = ['Cave', 'Salon'];

  test('le gel et la fenêtre ouverte donnent chacun leur pastille', () {
    final vBadges = planBadges(
      pAlerts: [alert('cave-1', AlertKind.frost), alert('salon-1', AlertKind.window)],
      pRooms: vRooms,
      pPlanRooms: vPlan,
    );

    expect(vBadges, {'Cave': PlanBadge.frost, 'Salon': PlanBadge.windowOpen});
  });

  test('une fenêtre restée ouverte compte comme une fenêtre ouverte', () {
    final vBadges = planBadges(
      pAlerts: [alert('salon-1', AlertKind.windowLeftOpen)],
      pRooms: vRooms,
      pPlanRooms: vPlan,
    );

    expect(vBadges['Salon'], PlanBadge.windowOpen);
  });

  test('avec deux alertes, la pièce garde la plus grave, dans n\'importe quel ordre', () {
    final vFrostLast = planBadges(
      pAlerts: [alert('salon-1', AlertKind.window), alert('salon-2', AlertKind.frost)],
      pRooms: vRooms,
      pPlanRooms: vPlan,
    );
    final vFrostFirst = planBadges(
      pAlerts: [alert('salon-2', AlertKind.frost), alert('salon-1', AlertKind.window)],
      pRooms: vRooms,
      pPlanRooms: vPlan,
    );

    expect(vFrostLast['Salon'], PlanBadge.frost);
    expect(vFrostFirst['Salon'], PlanBadge.frost);
  });

  test('les autres alertes, les capteurs sans pièce et les pièces hors plan sont ignorés', () {
    final vBadges = planBadges(
      pAlerts: [
        alert('cave-1', AlertKind.humidity),
        alert('inconnu', AlertKind.frost),
        alert('dehors', AlertKind.frost),
      ],
      pRooms: vRooms,
      pPlanRooms: vPlan,
    );

    expect(vBadges, isEmpty);
  });
}
