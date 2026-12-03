import '../logic/native_action.dart';
import '../storage/background_files.dart';
import '../storage/native_inbox.dart';
import 'onecta_controller.dart';
import 'plan_controller.dart';

/// Applique les demandes natives en attente. Pour l'absence, la dernière de « absent » et « retour »
/// l'emporte ; « éteindre les clims » et « aération » s'appliquent chacune une fois, si le contrôleur
/// qu'elles demandent est fourni. Renvoie la dernière demande reçue, null quand la boîte était vide.
Future<NativeAction?> applyNativeActions({
  required NativeInbox pInbox,
  required PlanController pPlan,
  required DateTime pNow,
  OnectaController? pOnecta,
  BackgroundFiles? pFiles,
}) async {
  final vAll = await pInbox.take();
  switch (lastNativeAction(vAll.where(isAbsenceAction).toList())) {
    case NativeAction.away:
      await pPlan.setVacation(awayVacation(pNow));
    case NativeAction.back:
      await pPlan.setVacation(null);
    case _:
      break;
  }
  if (vAll.contains(NativeAction.acOff)) {
    await pPlan.switchOffAc();
    await pOnecta?.switchOffAll();
  }
  if (vAll.contains(NativeAction.airing) && pFiles != null) {
    final vMinutes = (await pFiles.airingSettings()).minutes;
    await pFiles.setAiringUntil(pNow.add(Duration(minutes: vMinutes)));
  }

  return lastNativeAction(vAll);
}
