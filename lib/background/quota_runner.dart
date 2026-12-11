import 'dart:io';

import '../logic/onecta_account.dart';
import '../logic/onecta_quota.dart';
import '../storage/onecta_store.dart';
import 'alert_notifier.dart';

/// Prévient une fois par jour quand les requêtes du cloud Onecta approchent de la limite. Le jour
/// prévenu est noté à côté des autres fichiers pour ne pas répéter l'avis à chaque tour. Renvoie
/// true quand une notification part.
Future<bool> sendQuotaAlertIfDue({
  required Directory pFolder,
  required DateTime pNow,
  required AlertNotifier pNotifier,
}) async {
  final vFile = File('${pFolder.path}/quota-prevenu.txt');
  final vToday = OnectaBudget.dayKey(pNow);
  if (await vFile.exists() && (await vFile.readAsString()).trim() == vToday) {
    return false;
  }
  final vData = await FileOnectaStore(File('${pFolder.path}/onecta.json')).load();
  final vNotice = onectaQuotaNotice(vData.budget.usedOn(pNow));
  if (vNotice == null) {
    return false;
  }
  await pNotifier.showSummary(vNotice.title, vNotice.body, pId: quotaNotificationId);
  await vFile.writeAsString(vToday, flush: true);

  return true;
}
