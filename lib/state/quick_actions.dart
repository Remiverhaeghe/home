import '../logic/scenarios.dart';
import 'pellet_controller.dart';
import 'plan_controller.dart';

/// Départ : une absence qui dure jusqu'au matin de [pReturnDay], le poêle éteint. Renvoie false
/// quand ce jour n'est pas après maintenant : il n'y a rien à programmer.
Future<bool> leaveHome({
  required PlanController pPlan,
  required DateTime Function() pClock,
  required DateTime pReturnDay,
  PelletController? pPellet,
}) async {
  final vAbsence = departure(pClock(), pReturnDay);
  if (vAbsence == null) {
    return false;
  }
  await pPlan.setVacation(vAbsence);
  if (pPellet?.stove != null) {
    await pPellet!.setPower(pOn: false);
  }
  await pPlan.tick(pClock());

  return true;
}

/// Retour : l'absence s'arrête et le pilotage reprend.
Future<void> backHome(PlanController pPlan, DateTime Function() pClock) async {
  await pPlan.setVacation(null);
  await pPlan.tick(pClock());
}
