import 'package:flutter/foundation.dart';

import '../logic/alerts.dart';
import '../logic/daikin.dart' show isPrivateAddress;
import '../logic/house_timeline.dart';
import '../logic/relay.dart';
import '../logic/relay_away.dart';
import '../logic/relay_state.dart';
import '../net/relay_link.dart';
import 'access_controls.dart';
import '../storage/detail_log.dart';
import '../logic/command_history.dart';
import 'command_log.dart';
import '../storage/relay_store.dart';
import '../logic/fire_and_log.dart';

/// Ce qui empêche d'ajouter un bouton.
enum RelayAddProblem { emptyName, notPrivate }

/// Résultat d'un appui.
enum PressResult { sent, tooSoon, failed, readOnly }

/// Délai minimal entre deux appuis sur le même bouton : un double toucher ne doit pas ouvrir puis
/// refermer une porte.
const pressLockout = Duration(seconds: 5);

/// Boutons à relais de la maison et leurs commandes.
class RelayController extends ChangeNotifier {
  RelayController(
    this._store,
    this._link, {
    DateTime Function() clock = DateTime.now,
    this.detail,
    this.readOnly,
    this.commands,
    RelayStateStore? stateStore,
  }) : _clock = clock,
       _stateStore = stateStore;

  final RelayStore _store;
  final RelayLink _link;
  final DateTime Function() _clock;
  final RelayStateStore? _stateStore;

  /// Journal détaillé : chaque impulsion envoyée y est notée pour la chronologie.
  final DetailLog? detail;

  /// Lecture seule : aucune impulsion n'est envoyée tant qu'elle est active.
  final ReadOnlyController? readOnly;

  /// Historique des commandes, toujours tenu.
  final CommandLog? commands;
  List<RelayButton> _buttons = [];
  final _lastPress = <String, DateTime>{};
  var _histories = <String, RelayHistory>{};

  /// Ouvertures déjà signalées pendant cette absence : une alerte par ouverture, pas une par tour.
  final _awayAlerted = <String>{};

  List<RelayButton> get buttons => List.unmodifiable(_buttons);

  Future<void> load() async {
    _buttons = await _store.load();
    _histories = await _stateStore?.load() ?? {};
    notifyListeners();
  }

  /// Ajoute un bouton. Renvoie le motif du refus, null si c'est fait.
  Future<RelayAddProblem?> add(RelayButton pButton) async {
    if (pButton.name.trim().isEmpty) {
      return RelayAddProblem.emptyName;
    }
    final vHost = pButton.host.trim();
    if (!isPrivateAddress(vHost)) {
      return RelayAddProblem.notPrivate;
    }
    _buttons = [
      ..._buttons,
      RelayButton(
        name: pButton.name.trim(),
        host: vHost,
        kind: pButton.kind,
        model: pButton.model,
        channel: pButton.channel,
        pulseSeconds: pButton.pulseSeconds.clamp(1, maxPulseSeconds),
        action: pButton.action,
        target: pButton.target?.trim(),
      ),
    ];
    await _store.save(_buttons);
    notifyListeners();

    return null;
  }

  Future<void> remove(RelayButton pButton) async {
    _buttons = [
      for (final vButton in _buttons)
        if (!identical(vButton, pButton)) vButton,
    ];
    _lastPress.remove(_keyOf(pButton));
    // La position de l'ouverture reste tant qu'un autre bouton la commande encore
    if (!_buttons.any((pOther) => pOther.stateKey == pButton.stateKey)) {
      _histories = {..._histories}..remove(pButton.stateKey);
      await _saveStates();
    }
    await _store.save(_buttons);
    notifyListeners();
  }

  static String _keyOf(RelayButton pButton) => pButton.key;

  /// Position estimée du bouton d'après les ordres envoyés depuis la dernière confirmation.
  RelayEstimate estimateOf(RelayButton pButton) {
    final vHistory = _histories[pButton.stateKey];
    if (vHistory == null) {
      return const RelayEstimate.unknown();
    }

    return estimateRelay(
      pPresses: vHistory.presses,
      pConfirmed: vHistory.confirmed,
      pNow: _clock(),
      pTravel: relayTravel(pButton.kind),
    );
  }

  /// L'utilisateur dit où en est la porte ou le Velux : tout ce qui précède est oublié.
  Future<void> confirm(RelayButton pButton, RelayPosition pPosition) async {
    _histories = {
      ..._histories,
      pButton.stateKey: (_histories[pButton.stateKey] ?? const RelayHistory()).withConfirmation(
        RelayConfirmation(position: pPosition, at: _clock()),
      ),
    };
    await _saveStates();
    notifyListeners();
  }

  Future<void> _saveStates() async {
    try {
      await _stateStore?.save(_histories);
    } on Object catch (pError, pStack) {
      noteQuietFailure('relais : position estimée', pError, pStack);
      // La position estimée n'est qu'une aide : ne jamais bloquer une commande pour elle
    }
  }

  /// Envoie l'impulsion, sauf si le même bouton vient d'être pressé.
  Future<PressResult> press(RelayButton pButton) async {
    if (readOnly?.on ?? false) {
      return PressResult.readOnly;
    }
    final vNow = _clock();
    final vLast = _lastPress[_keyOf(pButton)];
    if (vLast != null && vNow.difference(vLast) < pressLockout) {
      return PressResult.tooSoon;
    }
    try {
      await _link.pulse(pButton);
    } on RelayException {
      return PressResult.failed;
    }
    _lastPress[_keyOf(pButton)] = vNow;
    _histories = {
      ..._histories,
      pButton.stateKey: (_histories[pButton.stateKey] ?? const RelayHistory()).withPress(
        RelayPress(action: pButton.action, at: vNow),
      ),
    };
    await _saveStates();
    notifyListeners();
    try {
      await detail?.note(eventTopic, 'relais « ${pButton.name} » : impulsion');
    } on Object {
      // Le journal ne doit jamais bloquer un relais
    }
    await commands?.add(CommandKind.relay, 'relais « ${pButton.name} » : impulsion');

    return PressResult.sent;
  }

  /// Pendant une absence, ferme les ouvertures dont l'utilisateur a demandé la fermeture et signale
  /// les autres, une seule fois chacune. Renvoie les alertes nouvelles. Hors absence, ne fait rien
  /// et oublie ce qui a été signalé : la prochaine absence prévient de nouveau.
  Future<List<SensorAlert>> handleAway({required bool pAway}) async {
    final vTasks = relayAwayTasks(pButtons: _buttons, pEstimate: estimateOf, pAway: pAway);
    final rAlerts = <SensorAlert>[];
    final vOpen = <String>{};
    for (final vTask in vTasks) {
      final vKey = vTask.button.stateKey;
      if (vTask.step == RelayAwayStep.close && await press(vTask.button) == PressResult.sent) {
        try {
          await detail?.note(
            eventTopic,
            'relais « ${vTask.button.name} » : fermé pendant l\'absence',
          );
        } on Object {
          // Le journal ne doit jamais bloquer un relais
        }
        continue;
      }
      vOpen.add(vKey);
      if (_awayAlerted.add(vKey)) {
        rAlerts.add(SensorAlert(sensorName: vTask.button.name, kind: AlertKind.relayOpenAway));
      }
    }
    _awayAlerted.retainAll(vOpen);

    return rAlerts;
  }
}
