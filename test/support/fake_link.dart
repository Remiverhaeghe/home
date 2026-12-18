import 'dart:async';

import 'package:home/ble/tp357_link.dart';
import 'package:home/logic/tp357.dart';

/// Liaison Bluetooth de test : les capteurs et les trames sont poussés à la main.
class FakeTp357Link implements Tp357Link {
  final devices = StreamController<Tp357Device>.broadcast();
  final liveValues = StreamController<TempHumidity>.broadcast();
  final historyFrames = StreamController<List<int>>.broadcast();
  final requested = <(String, HistoryPeriod)>[];
  final probeLines = StreamController<String>.broadcast();
  final probed = <String>[];
  var resets = 0;
  final historyProbed = <(String, List<int>)>[];
  final historyLines = StreamController<String>.broadcast();

  /// Referme tous les flux de test.
  Future<void> close() async {
    await Future.wait([
      devices.close(),
      liveValues.close(),
      historyFrames.close(),
      probeLines.close(),
      historyLines.close(),
    ]);
  }

  @override
  Stream<Tp357Device> scan() => devices.stream;

  @override
  Stream<TempHumidity> live(String pDeviceId) => liveValues.stream;

  @override
  Stream<List<int>> rawHistory(String pDeviceId, HistoryPeriod pPeriod) {
    requested.add((pDeviceId, pPeriod));

    return historyFrames.stream;
  }

  @override
  Stream<String> probeProtocol(String pDeviceId) {
    probed.add(pDeviceId);

    return probeLines.stream;
  }

  @override
  Stream<String> probeHistory(String pDeviceId, DateTime pNow, List<int> pWindows) {
    historyProbed.add((pDeviceId, pWindows));

    return historyLines.stream;
  }

  @override
  Future<void> reset() async => resets++;
}
