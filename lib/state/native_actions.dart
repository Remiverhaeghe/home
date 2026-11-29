import '../logic/native_action.dart';
import '../storage/native_inbox.dart';
import 'plan_controller.dart';

/// Applique les demandes natives en attente : la dernière l'emporte. Renvoie l'action appliquée,
/// null quand la boîte était vide.
Future<NativeAction?> applyNativeActions({
  required NativeInbox pInbox,
  required PlanController pPlan,
  required DateTime pNow,
}) async {
  final vAction = lastNativeAction(await pInbox.take());
  switch (vAction) {
    case NativeAction.away:
      await pPlan.setVacation(awayVacation(pNow));
    case NativeAction.back:
      await pPlan.setVacation(null);
    case null:
      break;
  }

  return vAction;
}
