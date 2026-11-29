import 'dart:async';

import '../background/background_control.dart';
import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/self_test.dart';
import '../net/local_network.dart';
import '../state/ac_controller.dart';
import '../state/pellet_controller.dart';
import '../state/relay_controller.dart';
import '../storage/background_files.dart';

/// Un relevé en arrière-plan plus vieux que cela est en retard (le service passe toutes les
/// cinq minutes, souvent quinze en économie).
const selfTestLastReadLimit = Duration(minutes: 20);

/// Les vérifications de « Tout tester » pour ce que l'appli a sous la main : service, batterie,
/// réseau local, Bluetooth, dernier relevé, chaque clim, le poêle. Les relais ne sont jamais
/// essayés : une impulsion commanderait la porte ou le Velux.
List<SelfTestCheck> buildSelfTestChecks(
  AppLocalizations pTexts, {
  BackgroundControl? background,
  BackgroundFiles? files,
  Tp357Link? link,
  AcController? ac,
  PelletController? pellet,
  RelayController? relays,
  Future<String> Function() localNetwork = requestLocalNetwork,
  DateTime Function() clock = DateTime.now,
  Duration bluetoothWait = const Duration(seconds: 8),
}) {
  Future<void>? vAcRefreshed;
  Future<void> refreshAc() => vAcRefreshed ??= ac!.refresh();

  return [
    if (background != null)
      SelfTestCheck(
        title: pTexts.selfTestService,
        run: () async => await background.isRunning()
            ? CheckResult(CheckState.ok, pTexts.selfTestServiceOk)
            : CheckResult(CheckState.failed, pTexts.selfTestServiceOff),
      ),
    if (background != null)
      SelfTestCheck(
        title: pTexts.selfTestBattery,
        run: () async => await background.isIgnoringBatteryOptimizations()
            ? CheckResult(CheckState.ok, pTexts.selfTestBatteryOk)
            : CheckResult(CheckState.warning, pTexts.selfTestBatteryLimited),
      ),
    SelfTestCheck(
      title: pTexts.selfTestNetwork,
      run: () async {
        final vStatus = await localNetwork();

        return vStatus == 'granted'
            ? CheckResult(CheckState.ok, pTexts.selfTestNetworkOk)
            : CheckResult(CheckState.warning, pTexts.selfTestNetworkOther(vStatus));
      },
    ),
    if (link != null)
      SelfTestCheck(
        title: pTexts.selfTestBluetooth,
        run: () async {
          try {
            await link.scan().first.timeout(bluetoothWait);

            return CheckResult(CheckState.ok, pTexts.selfTestBluetoothOk);
          } on TimeoutException {
            return CheckResult(
              CheckState.warning,
              pTexts.selfTestBluetoothNone(bluetoothWait.inSeconds),
            );
          }
        },
      ),
    if (files != null)
      SelfTestCheck(
        title: pTexts.selfTestLastRead,
        run: () async {
          final vHealth = await files.loadHealth();
          final vLasts = [
            for (final vSensor in vHealth.sensors.values)
              if (vSensor.lastOk != null) vSensor.lastOk!,
          ]..sort();
          if (vLasts.isEmpty) {
            return CheckResult(CheckState.warning, pTexts.selfTestLastReadNone);
          }
          final vAge = clock().difference(vLasts.last);

          return vAge > selfTestLastReadLimit
              ? CheckResult(CheckState.warning, pTexts.selfTestLastReadOld(vAge.inMinutes))
              : CheckResult(CheckState.ok, pTexts.selfTestLastReadOk(vAge.inMinutes));
        },
      ),
    if (ac != null)
      for (final vUnit in ac.units)
        SelfTestCheck(
          title: pTexts.selfTestAc(vUnit.name),
          run: () async {
            await refreshAc();

            return ac.statusOf(vUnit.host)?.state != null
                ? CheckResult(CheckState.ok, pTexts.selfTestAcOk)
                : CheckResult(CheckState.failed, pTexts.selfTestAcFailed);
          },
        ),
    if (pellet != null && pellet.stove != null)
      SelfTestCheck(
        title: pTexts.selfTestStove,
        run: () async {
          await pellet.refresh();

          return pellet.failed
              ? CheckResult(CheckState.failed, pTexts.selfTestStoveFailed)
              : CheckResult(CheckState.ok, pTexts.selfTestStoveOk);
        },
      ),
    if (relays != null && relays.buttons.isNotEmpty)
      SelfTestCheck(
        title: pTexts.selfTestRelays,
        run: () async =>
            CheckResult(CheckState.skipped, pTexts.selfTestRelaysSkipped(relays.buttons.length)),
      ),
  ];
}
