import '../ble/tp357_link.dart';
import '../logic/history_fill.dart';
import '../logic/reading.dart';
import '../logic/tp357s.dart';
import '../logic/tp357s_history.dart';
import '../storage/background_files.dart';
import 'sensors_controller.dart';

/// Ce qu'une récupération d'historique a donné.
typedef HistoryFetchResult = ({int imported, HistoryFill fill, double? gap, bool completed});

const _noFill = HistoryFill(gaps: 0, filled: 0, added: 0);

/// Récupère l'historique d'un TP357S, le range dans les relevés et mesure ce qu'il apporte.
///
/// Tant que la récupération dure, [pFiles] porte la marque « Bluetooth occupé » que le service
/// d'arrière-plan respecte, renouvelée toutes les quelques secondes. [pCancelled] est regardé à
/// chaque ligne reçue ; une récupération arrêtée n'importe rien.
Future<HistoryFetchResult> fetchHistory({
  required Tp357Link pLink,
  required Tp357Device pDevice,
  required SensorsController pController,
  required DateTime pAt,
  BackgroundFiles? pFiles,
  void Function(int pFrames)? pOnFrames,
  bool Function()? pCancelled,
}) async {
  final vLines = <String>[];
  var vFrames = 0;
  var vCompleted = false;
  DateTime? vMarked;
  try {
    await for (final vLine in pLink.probeHistory(pDevice.id, pAt, tp357sWindows)) {
      if (pCancelled?.call() ?? false) {
        break;
      }
      final vNow = DateTime.now();
      if (pFiles != null && (vMarked == null || vNow.difference(vMarked).inSeconds >= 10)) {
        vMarked = vNow;
        await pFiles.markBluetoothBusy(vNow);
      }
      vLines.add(vLine);
      if (vLine.startsWith('notification')) {
        vFrames++;
        pOnFrames?.call(vFrames);
      }
      if (vLine.startsWith('relevé terminé')) {
        vCompleted = true;
        break;
      }
      if (vLine.startsWith('relevé interrompu')) {
        break;
      }
    }
  } finally {
    await pFiles?.clearBluetoothBusy();
  }
  if (!vCompleted) {
    return (imported: 0, fill: _noFill, gap: null, completed: false);
  }
  final vHistory = readingsFromProbe(vLines, tp357sWindows, pAt);
  final vOwn = <Reading>[
    for (final vSensor in pController.sensors)
      if (vSensor.name == pDevice.name) ...vSensor.readings,
  ];
  final vFill = historyFill(vOwn, vHistory);
  final vGap = meanTempGap(vOwn, vHistory);
  final vCount = vHistory.isEmpty
      ? 0
      : await pController.importReadings(pDevice.name, vHistory);

  return (imported: vCount, fill: vFill, gap: vGap, completed: true);
}
