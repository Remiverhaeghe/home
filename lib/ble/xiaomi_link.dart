import 'dart:async';

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';

import '../logic/xiaomi_atc.dart';

/// Écoute des annonces des thermo-hygromètres Xiaomi au micrologiciel libre ATC ; remplacée par une
/// fausse dans les tests. Les capteurs annoncent leur mesure sans connexion : rien à ouvrir, rien
/// qui gêne l'appli du fabricant.
abstract interface class XiaomiLink {
  /// Mesures annoncées pendant [pListen], une par trame reçue.
  Stream<AtcReading> listen(Duration pListen);
}

/// Bluetooth basse consommation du téléphone, après l'accord de l'utilisateur.
class BleXiaomiLink implements XiaomiLink {
  final _aBle = FlutterReactiveBle();

  /// Service des annonces environnementales (0x181A).
  static final _service = Uuid.parse('0000181A-0000-1000-8000-00805F9B34FB');

  @override
  Stream<AtcReading> listen(Duration pListen) async* {
    final vStatus = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    if (vStatus[Permission.bluetoothScan] == PermissionStatus.permanentlyDenied) {
      return;
    }
    final vScan = _aBle
        .scanForDevices(withServices: [_service])
        .timeout(pListen, onTimeout: (pSink) => pSink.close());
    await for (final vDevice in vScan) {
      final vData = vDevice.serviceData[_service];
      final vReading = vData == null ? null : parseAtcFrame(vData);
      if (vReading != null) {
        yield vReading;
      }
    }
  }
}
