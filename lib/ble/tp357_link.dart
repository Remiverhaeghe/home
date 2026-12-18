import 'dart:async';

import 'package:flutter_reactive_ble/flutter_reactive_ble.dart';
import 'package:permission_handler/permission_handler.dart';

import '../logic/tp357.dart';
import '../logic/tp357s.dart';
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

  /// Relevé du protocole d'un capteur : caractéristiques et leurs droits, puis réponses aux
  /// demandes d'historique connues, une ligne de texte par fait. Sert à décoder un TP357S.
  Stream<String> probeProtocol(String pDeviceId);

  /// Séquence de l'appli du fabricant pour l'historique d'un TP357S, avec chaque fenêtre de
  /// [pWindows] minutes ; une ligne de texte par trame, pour décoder les fenêtres plus courtes.
  Stream<String> probeHistory(String pDeviceId, DateTime pNow, List<int> pWindows);

  /// Remet à zéro la liaison Bluetooth de l'appli (le plugin), quand les connexions ne remontent plus
  /// aucun état.
  Future<void> reset();
}

/// Bluetooth basse consommation du téléphone, après l'accord de l'utilisateur.
class BleTp357Link implements Tp357Link {
  final _aBle = FlutterReactiveBle();

  /// Reçoit le palier de pile lu dans l'annonce d'un capteur trouvé ; fixé une fois par l'appli et
  /// par le service d'arrière-plan, qui rangent le palier dans `piles.json`.
  static void Function(String pName, Tp357Battery pLevel)? onBatterySeen;

  /// Reçoit la force du signal (RSSI) de chaque capteur trouvé, rangée dans `signal.json`.
  static void Function(String pName, int pRssi)? onSignalSeen;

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
        final vBattery = parseAdvertisementBattery(vDevice.manufacturerData);
        if (vBattery != null) {
          onBatterySeen?.call(vDevice.name, vBattery);
        }
        onSignalSeen?.call(vDevice.name, vDevice.rssi);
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
        // Plus personne n'écoute : le flux est terminé
        await rController.close();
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

  @override
  Stream<String> probeProtocol(String pDeviceId) {
    final vOut = StreamController<String>();
    unawaited(_probe(pDeviceId, vOut));

    return vOut.stream;
  }

  /// Écrit le relevé dans [pOut] puis le ferme. On n'écrit que dans les services du capteur
  /// (`00010203…` et `000001bf…`), jamais dans la mise à jour du micrologiciel (`0000fe59…`).
  Future<void> _probe(String pDeviceId, StreamController<String> pOut) async {
    StreamSubscription<ConnectionStateUpdate>? vConnection;
    final vNotifications = <StreamSubscription<List<int>>>[];
    try {
      final vReady = Completer<void>();
      vConnection = _aBle.connectToDevice(id: pDeviceId).listen((pUpdate) {
        pOut.add('connexion : ${pUpdate.connectionState.name}');
        if (pUpdate.connectionState == DeviceConnectionState.connected && !vReady.isCompleted) {
          vReady.complete();
        }
      }, onError: (Object pError) => pOut.add('connexion en erreur : ${errorKind(pError)}'));
      await vReady.future.timeout(const Duration(seconds: 40));
      await _aBle.discoverAllServices(pDeviceId);
      final vServices = await _aBle.getDiscoveredServices(pDeviceId);
      final vWritable = <QualifiedCharacteristic>[];
      for (final vService in vServices) {
        final vUsable = isProbeWritableService(vService.id.toString());
        for (final vCharacteristic in vService.characteristics) {
          final vQualified = QualifiedCharacteristic(
            serviceId: vService.id,
            characteristicId: vCharacteristic.id,
            deviceId: pDeviceId,
          );
          pOut.add(
            characteristicTrace(
              service: vService.id.toString(),
              characteristic: vCharacteristic.id.toString(),
              readable: vCharacteristic.isReadable,
              write: vCharacteristic.isWritableWithResponse,
              writeNoResponse: vCharacteristic.isWritableWithoutResponse,
              notify: vCharacteristic.isNotifiable,
              indicate: vCharacteristic.isIndicatable,
            ),
          );
          if (vCharacteristic.isNotifiable || vCharacteristic.isIndicatable) {
            vNotifications.add(
              _aBle
                  .subscribeToCharacteristic(vQualified)
                  .listen(
                    (pFrame) => pOut.add('notification ${vCharacteristic.id} : ${hexOf(pFrame)}'),
                    onError: (Object pError) => pOut.add(
                      'abonnement ${vCharacteristic.id} en erreur : ${errorKind(pError)}',
                    ),
                  ),
            );
          }
          if (vUsable &&
              (vCharacteristic.isWritableWithResponse ||
                  vCharacteristic.isWritableWithoutResponse)) {
            vWritable.add(vQualified);
          }
        }
      }
      await Future<void>.delayed(const Duration(seconds: 3));
      for (final vTarget in vWritable) {
        for (final vPeriod in HistoryPeriod.values) {
          final vRequest = historyRequest(vPeriod);
          pOut.add('écriture ${vTarget.characteristicId} : ${hexOf(vRequest)}');
          try {
            await _aBle.writeCharacteristicWithoutResponse(vTarget, value: vRequest);
          } on Object catch (pError) {
            pOut.add('écriture refusée : ${errorKind(pError)}');
          }
          await Future<void>.delayed(const Duration(seconds: 4));
        }
      }
      pOut.add('relevé terminé');
    } on Object catch (pError) {
      pOut.add('relevé interrompu : ${errorKind(pError)}');
    } finally {
      for (final vSubscription in vNotifications) {
        await vSubscription.cancel();
      }
      await vConnection?.cancel();
      await pOut.close();
    }
  }

  @override
  Stream<String> probeHistory(String pDeviceId, DateTime pNow, List<int> pWindows) {
    final vOut = StreamController<String>();
    unawaited(_probeHistory(pDeviceId, pNow, pWindows, vOut));

    return vOut.stream;
  }

  Future<void> _probeHistory(
    String pDeviceId,
    DateTime pNow,
    List<int> pWindows,
    StreamController<String> pOut,
  ) async {
    StreamSubscription<ConnectionStateUpdate>? vConnection;
    StreamSubscription<List<int>>? vFrames;
    try {
      final vReady = Completer<void>();
      vConnection = _aBle.connectToDevice(id: pDeviceId).listen((pUpdate) {
        if (pUpdate.connectionState == DeviceConnectionState.connected && !vReady.isCompleted) {
          vReady.complete();
        }
      }, onError: (Object pError) => pOut.add('connexion en erreur : ${errorKind(pError)}'));
      await vReady.future.timeout(const Duration(seconds: 40));
      final vNotify = await _find(pDeviceId, tp357NotifyCharacteristic);
      final vWrite = await _find(pDeviceId, tp357WriteCharacteristic);
      if (vNotify == null || vWrite == null) {
        pOut.add('caractéristiques introuvables');
        return;
      }
      var vLastFrame = DateTime.now();
      vFrames = _aBle.subscribeToCharacteristic(vNotify).listen((pFrame) {
        vLastFrame = DateTime.now();
        pOut.add('notification ${hexOf(pFrame)}');
      });
      Future<void> send(String pLabel, List<int> pBytes) async {
        pOut.add('$pLabel ${hexOf(pBytes)}');
        await _aBle.writeCharacteristicWithoutResponse(vWrite, value: pBytes);
      }

      await send('heure', tp357sTimeSync(pNow));
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await send('demande', tp357sHello());
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await send('demande', tp357sInfo());
      await Future<void>.delayed(const Duration(milliseconds: 300));
      for (final vWindow in pWindows) {
        pOut.add('fenêtre $vWindow minutes');
        vLastFrame = DateTime.now();
        await send('historique', tp357sHistoryRequest(pNow, vWindow));
        final vStart = DateTime.now();
        // Fin de la réponse : 5 s sans trame, ou 90 s au plus
        while (DateTime.now().difference(vLastFrame) < const Duration(seconds: 5) &&
            DateTime.now().difference(vStart) < const Duration(seconds: 90)) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      pOut.add('relevé terminé');
    } on Object catch (pError) {
      pOut.add('relevé interrompu : ${errorKind(pError)}');
    } finally {
      await vFrames?.cancel();
      await vConnection?.cancel();
      await pOut.close();
    }
  }

  @override
  Future<void> reset() async {
    try {
      await _aBle.deinitialize();
      await _aBle.initialize();
    } on Object catch (pError) {
      onTrace?.call('remise à zéro impossible : ${errorKind(pError)}');
    }
  }
}
