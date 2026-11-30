import 'dart:math';

import 'package:flutter/foundation.dart';

import '../logic/app_lock.dart';
import '../storage/lock_store.dart';

/// Résultat d'un essai de déverrouillage.
enum UnlockResult { ok, wrong, waiting }

/// Code d'accès à l'appli : le code n'est jamais gardé, seulement son empreinte. Trop d'essais
/// ratés imposent une attente de plus en plus longue.
class AppLockController extends ChangeNotifier {
  AppLockController(this._store, {DateTime Function()? clock, Random? random})
    : _clock = clock ?? DateTime.now,
      _random = random ?? Random.secure();

  final LockStore _store;
  final DateTime Function() _clock;
  final Random _random;
  LockData? _data;
  var _locked = false;
  DateTime? _pausedAt;

  /// Un code est réglé.
  bool get enabled => _data != null;

  /// L'écran de code est devant l'appli.
  bool get locked => _locked && enabled;

  /// Temps restant avant le prochain essai permis ; zéro si l'on peut essayer.
  Duration get waitLeft {
    final vUntil = _data?.lockedUntil;
    if (vUntil == null) {
      return Duration.zero;
    }
    final vLeft = vUntil.difference(_clock());

    return vLeft.isNegative ? Duration.zero : vLeft;
  }

  /// Relit le verrou ; l'appli démarre verrouillée quand un code est réglé.
  Future<void> load() async {
    _data = await _store.load();
    _locked = _data != null;
    notifyListeners();
  }

  /// Règle ou remplace le code ; l'appli reste déverrouillée. Faux si le code n'est pas valide.
  Future<bool> setPin(String pPin) async {
    if (!isValidPin(pPin)) {
      return false;
    }
    final vSalt = newSalt(_random);
    _data = LockData(salt: vSalt, hash: hashPin(pPin, vSalt));
    _locked = false;
    await _store.save(_data);
    notifyListeners();

    return true;
  }

  Future<UnlockResult> unlock(String pPin) async {
    final vResult = await _check(pPin);
    if (vResult == UnlockResult.ok) {
      _locked = false;
    }
    notifyListeners();

    return vResult;
  }

  /// Retire le code, à condition de donner le bon.
  Future<UnlockResult> removePin(String pPin) async {
    final vResult = await _check(pPin);
    if (vResult == UnlockResult.ok) {
      _data = null;
      _locked = false;
      await _store.save(null);
    }
    notifyListeners();

    return vResult;
  }

  /// Vérifie le code sans rien déverrouiller ; sans code défini, tout passe.
  Future<UnlockResult> verify(String pPin) async {
    final vResult = await _check(pPin);
    notifyListeners();

    return vResult;
  }

  Future<UnlockResult> _check(String pPin) async {
    final vData = _data;
    if (vData == null) {
      return UnlockResult.ok;
    }
    if (waitLeft > Duration.zero) {
      return UnlockResult.waiting;
    }
    if (vData.matches(pPin)) {
      if (vData.failures > 0) {
        _data = vData.withFailures(0, null);
        await _store.save(_data);
      }

      return UnlockResult.ok;
    }
    final vFailures = vData.failures + 1;
    final vWait = lockoutAfter(vFailures);
    _data = vData.withFailures(vFailures, vWait == Duration.zero ? null : _clock().add(vWait));
    await _store.save(_data);

    return UnlockResult.wrong;
  }

  /// Verrouille tout de suite.
  void lockNow() {
    if (enabled) {
      _locked = true;
      notifyListeners();
    }
  }

  /// L'appli passe en arrière-plan.
  void paused() => _pausedAt = _clock();

  /// L'appli revient au premier plan : elle se reverrouille si elle est restée partie assez
  /// longtemps ; un sélecteur de fichier ou un coup d'œil à une notification ne la verrouille pas.
  void resumed() {
    final vAt = _pausedAt;
    _pausedAt = null;
    if (vAt != null && _clock().difference(vAt) >= relockAfter) {
      lockNow();
    }
  }
}

/// Lecture seule : l'appli n'envoie plus aucune commande, ni à une clim ni à un relais, ni pour
/// allumer le poêle. Éteindre le poêle reste permis, c'est la sécurité.
class ReadOnlyController extends ChangeNotifier {
  ReadOnlyController(this._store);

  final ReadOnlyStore _store;
  var _on = false;

  bool get on => _on;

  Future<void> load() async {
    _on = await _store.load();
    notifyListeners();
  }

  Future<void> set({required bool pOn}) async {
    _on = pOn;
    await _store.save(pOn: pOn);
    notifyListeners();
  }
}

/// Les deux protections réunies, pour les passer d'un bloc aux écrans.
class AccessControls {
  const AccessControls({required this.lock, required this.readOnly});

  final AppLockController lock;
  final ReadOnlyController readOnly;
}
