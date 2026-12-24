import 'dart:io';

import '../../logic/onecta_account.dart';
import '../../logic/onecta_quota.dart';
import '../background_units.dart';
import '../../storage/onecta_store.dart';
import '../notify/alert_notifier.dart';

/// Prévient quand les requêtes du cloud Onecta approchent de la limite : une fois à l'approche, une
/// seconde fois juste avant l'arrêt des commandes. Le jour et le niveau prévenus sont notés à côté
/// des autres fichiers pour ne pas répéter l'avis à chaque tour. Renvoie true quand une
/// notification part.
Future<bool> sendQuotaAlertIfDue({
  required Directory pFolder,
  required DateTime pNow,
  required AlertNotifier pNotifier,
}) async {
  final vFile = File('${pFolder.path}/quota-prevenu.txt');
  final vToday = OnectaBudget.dayKey(pNow);
  final vDone = await _doneLevel(vFile, vToday);
  if (vDone >= 2) {
    return false;
  }
  final vData = await FileOnectaStore(File('${pFolder.path}/onecta.json')).load();
  final vUsed = vData.budget.usedOn(pNow);
  final vNotice = onectaQuotaNotice(
    vUsed,
    pLanguage: (await backgroundUnits(pFolder)).locale,
  );
  if (vNotice == null || onectaQuotaLevel(vUsed) <= vDone) {
    return false;
  }
  await pNotifier.showSummary(vNotice.title, vNotice.body, pId: quotaNotificationId);
  await vFile.writeAsString('$vToday:${onectaQuotaLevel(vUsed)}', flush: true);

  return true;
}

/// Niveau déjà annoncé aujourd'hui ; 0 pour un autre jour. Un ancien fichier, qui ne portait que le
/// jour, vaut le premier niveau.
Future<int> _doneLevel(File pFile, String pToday) async {
  if (!await pFile.exists()) {
    return 0;
  }
  final vParts = (await pFile.readAsString()).trim().split(':');
  if (vParts.first != pToday) {
    return 0;
  }

  return vParts.length > 1 ? int.tryParse(vParts[1]) ?? 1 : 1;
}
