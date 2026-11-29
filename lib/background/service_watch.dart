import '../logic/error_log.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import 'background_control.dart';

/// État du relevé en arrière-plan à un instant donné.
typedef ServiceStatus = ({int followed, bool running, bool exempt, bool started});

/// Vérifie le relevé en arrière-plan au démarrage de l'appli et le relance s'il devrait tourner :
/// des capteurs sont suivis mais le service est arrêté (téléphone redémarré, appli fermée de force).
/// Chaque constat va au journal détaillé, pour savoir ce qui a été tenté et pourquoi.
Future<ServiceStatus> ensureReadingService({
  required BackgroundFiles pFiles,
  required BackgroundControl pControl,
  required DetailLog pDetail,
  required String pTitle,
  required String pText,
}) async {
  var vFollowed = 0;
  var vRunning = false;
  var vExempt = false;
  var vStarted = false;
  try {
    vFollowed = (await pFiles.loadFollowed()).length;
    vRunning = await pControl.isRunning();
    vExempt = await pControl.isIgnoringBatteryOptimizations();
    await pDetail.note('service', 'version $appVersionFull');
    await pDetail.note(
      'service',
      'démarrage de l\'appli : $vFollowed capteur(s) suivi(s), service '
          '${vRunning ? 'en marche' : 'arrêté'}, économie de batterie '
          '${vExempt ? 'désactivée pour Home' : 'active (Android peut couper le relevé)'}',
    );
    if (vFollowed == 0) {
      await pDetail.note(
        'service',
        'aucun capteur suivi en arrière-plan : aucun relevé ne se fera appli fermée',
      );
    } else if (!vRunning) {
      vStarted = await pControl.start(pTitle: pTitle, pText: pText);
      await pDetail.note(
        'service',
        vStarted ? 'service relancé' : 'relance refusée (accord pour les notifications ?)',
      );
    }
  } on Object catch (pCaught) {
    await pDetail.note('service', 'vérification en échec : ${pCaught.runtimeType}');
  }

  return (followed: vFollowed, running: vRunning || vStarted, exempt: vExempt, started: vStarted);
}
