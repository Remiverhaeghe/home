import '../logic/temp_origin.dart';
import 'ac_controller.dart';
import 'onecta_controller.dart';

/// Relit les sondes des clims pour l'accueil. Sans [pForce] (retour dans l'appli), seules les clims
/// du compte Daikin dont la dernière lecture date de [probeReadAge] ou plus sont relues. Avec
/// [pForce] (bouton de l'accueil), le compte Daikin et les clims du réseau sont relus tout de suite.
Future<void> refreshProbes({
  OnectaController? pOnecta,
  AcController? pAc,
  required DateTime pNow,
  bool pForce = false,
}) async {
  if (pOnecta != null && pOnecta.connected && (pForce || probesNeedRead(pOnecta.lastPoll, pNow))) {
    await pOnecta.refreshClims(pForce: true);
  }
  if (pForce && pAc != null && pAc.units.isNotEmpty) {
    await pAc.refresh();
  }
}
