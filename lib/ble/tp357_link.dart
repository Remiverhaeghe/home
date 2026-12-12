import 'dart:async';

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';

import '../logic/tp357.dart';
import '../logic/error_kind.dart';

typedef Tp357Device = ({String id, String name});

/// Liaison avec les capteurs TP357 ; remplacée par une fausse dans les tests.
abstract interface class Tp357Link {
  /// Capteurs TP357 à portée.
  Stream<Tp357Device> scan();

  /// Mesures en direct d'un capteur, tant qu'on écoute.
  Stream<TempHumidity> live(String pDeviceId);

  /// Trames brutes de l'historique d'une période, pour l'écran de diagnostic.
  Stream<List<int>> rawHistory(String pDeviceId, HistoryPeriod pPeriod);
}

/// Bluetooth basse consommation du téléphone, après l'accord de l'utilisateur.
class BleTp357Link implements Tp357Link {
  final _aBle = FlutterReactiveBle();

  /// Reçoit une phrase à chaque étape d'une connexion (état, abonnement, trames), pour le journal
  /// détaillé : sans elle, un délai dépassé ne dit pas où la connexion s'est arrêtée.
  void Function(String pStep)? onTrace;

  /// État du Bluetooth du téléphone (ready, poweredOff, unauthorized…), pour le journal et les
  /// alertes : un capteur « muet » n'est pas pareil qu'un Bluetooth coupé. La bibliothèque ne tient
  /// `status` à jour que si le flux d'état est écouté, ce que le service d'arrière-plan ne faisait
  /// jamais (état « unknown » même Bluetooth coupé) : on lit donc la première valeur du flux.
  Future<String> radioStatus() async {
    try {
      final vStatus = await _aBle.statusStream.first.timeout(const Duration(seconds: 2));

      return vStatus.name;
    } on Object {
      return _aBle.status.name;
    }
  }

  Future<bool> _allowed() async {
    // Déjà accordées : on ne redemande pas. Le service d'arrière-plan n'a pas d'écran pour la boîte
    // de demande, et `request()` y rendait un refus : la recherche revenait vide alors que
    // l'appli, ouverte, trouvait les quatre capteurs en 5 s.
    if (await Permission.bluetoothScan.isGranted && await Permission.bluetoothConnect.isGranted) {
      return true;
    }
    final vStatus = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      // Android 11 et avant : la recherche Bluetooth passe par la localisation
      Permission.locationWhenInUse,
    ].request();

    return vStatus[Permission.bluetoothConnect] != PermissionStatus.permanentlyDenied &&
        vStatus[Permission.bluetoothScan] != PermissionStatus.permanentlyDenied;
  }

  @override
  Stream<Tp357Device> scan() async* {
    if (!await _allowed()) {
      return;
    }
    final vSeen = <String>{};
    await for (final vDevice in _aBle.scanForDevices(withServices: const [])) {
      if (isTp357Name(vDevice.name) && vSeen.add(vDevice.id)) {
        onTrace?.call(
          advertisementTrace(vDevice.name, {
            for (final vEntry in vDevice.serviceData.entries) vEntry.key.toString(): vEntry.value,
          }, vDevice.manufacturerData),
        );
        yield (id: vDevice.id, name: vDevice.name);
      }
    }
  }

  /// Caractéristique du capteur portant cet identifiant. Le service qui la contient n'est pas
  /// connu à l'avance : on le lit sur le capteur.
  Future<QualifiedCharacteristic?> _find(String pDeviceId, String pUuid) async {
    final vTarget = Uuid.parse(pUuid);
    await _aBle.discoverAllServices(pDeviceId);
    final vServices = await _aBle.getDiscoveredServices(pDeviceId);
    onTrace?.call(
      servicesTrace([
        for (final vService in vServices)
          (
            id: vService.id.toString(),
            characteristics: [
              for (final vCharacteristic in vService.characteristics) vCharacteristic.id.toString(),
            ],
          ),
      ]),
    );
    for (final vService in vServices) {
      for (final vCharacteristic in vService.characteristics) {
        if (vCharacteristic.id == vTarget) {
          return QualifiedCharacteristic(
            serviceId: vService.id,
            characteristicId: vTarget,
            deviceId: pDeviceId,
          );
        }
      }
    }

    return null;
  }

  /// Trames reçues d'un capteur connecté ; [pOnReady] part une fois abonné.
  Stream<List<int>> _frames(String pDeviceId, Future<void> Function(String pDeviceId) pOnReady) {
    late final StreamController<List<int>> rController;
    StreamSubscription<ConnectionStateUpdate>? vConnection;
    StreamSubscription<List<int>>? vFrames;
    var vStarted = false;
    rController = StreamController<List<int>>(
      onListen: () {
        onTrace?.call('connexion lancée');
        vConnection = _aBle
            .connectToDevice(id: pDeviceId)
            .listen(
              (pUpdate) async {
                onTrace?.call('connexion : ${pUpdate.connectionState.name}');
                if (pUpdate.connectionState != DeviceConnectionState.connected || vStarted) {
                  return;
                }
                // Marqué tout de suite : une deuxième mise à jour ne doit pas rouvrir l'abonnement
                vStarted = true;
                final vNotify = await _find(pDeviceId, tp357NotifyCharacteristic);
                onTrace?.call(
                  vNotify == null
                      ? 'caractéristique introuvable'
                      : 'caractéristique trouvée, abonnement',
                );
                if (vNotify == null) {
                  rController.addError(StateError('Caractéristique du TP357 introuvable'));
                  return;
                }
                vFrames = _aBle.subscribeToCharacteristic(vNotify).listen((pFrame) {
                  onTrace?.call(frameTrace(pFrame));
                  rController.add(pFrame);
                }, onError: rController.addError);
                await pOnReady(pDeviceId);
              },
              onError: (Object pError) {
                onTrace?.call('connexion en erreur : ${errorKind(pError)}');
                rController.addError(pError);
              },
            );
      },
      onCancel: () async {
        await vFrames?.cancel();
        await vConnection?.cancel();
      },
    );

    return rController.stream;
  }

  @override
  Stream<TempHumidity> live(String pDeviceId) => _frames(
    pDeviceId,
    (_) async {},
  ).map(parseLiveFrame).where((pValue) => pValue != null).cast<TempHumidity>();

  @override
  Stream<List<int>> rawHistory(String pDeviceId, HistoryPeriod pPeriod) =>
      _frames(pDeviceId, (pId) async {
        final vWrite = await _find(pId, tp357WriteCharacteristic);
        if (vWrite == null) {
          throw StateError('Caractéristique d\'écriture du TP357 introuvable');
        }
        final vRequest = historyRequest(pPeriod);
        try {
          await _aBle.writeCharacteristicWithResponse(vWrite, value: vRequest);
        } catch (_) {
          // Le TP357S refuse l'écriture avec réponse (GATT_WRITE_NOT_PERMIT) :
          // on retente sans réponse, seul mode que la caractéristique annonce.
          await _aBle.writeCharacteristicWithoutResponse(vWrite, value: vRequest);
        }
      });
}
