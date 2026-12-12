import 'dart:math';

import 'package:flutter/foundation.dart';

import '../logic/command_history.dart';
import '../logic/onecta.dart';
import '../logic/onecta_account.dart';
import '../logic/onecta_change.dart';
import '../logic/onecta_fan.dart';
import '../logic/onecta_fan_controls.dart';
import '../net/onecta_link.dart';
import '../storage/detail_log.dart';
import '../storage/onecta_store.dart';
import 'access_controls.dart';
import 'command_log.dart';

/// Compte Daikin Onecta : connexion, état des climatisations lu dans le cloud et commandes. Daikin
/// limite à 200 requêtes par jour : l'état n'est relu qu'à la demande, au plus toutes les 15
/// minutes, et un compteur coupe les lectures avant la limite.
class OnectaController extends ChangeNotifier {
  OnectaController(
    this._store,
    this._link, {
    DateTime Function()? clock,
    Random? random,
    this.detail,
    this.readOnly,
    this.onRead,
    this.onState,
    this.commands,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  final OnectaStore _store;
  final OnectaLink _link;
  final DateTime Function() _clock;
  final Random _random;
  final DetailLog? detail;
  final ReadOnlyController? readOnly;

  /// Historique des commandes : chaque commande acceptée par Daikin y est notée, comme celles des
  /// clims du réseau, du poêle et des relais.
  final CommandLog? commands;

  /// Pourquoi les commandes en cours partent (le plan l'explique), ajouté à l'historique.
  String? _why;

  /// Appelé après chaque lecture réussie, avec les unités lues (pour ranger leurs sondes).
  final Future<void> Function(List<OnectaClim> pClims, DateTime pAt)? onRead;

  /// Appelé après chaque lecture réussie et chaque commande acceptée : l'état connu a changé.
  final Future<void> Function(List<OnectaClim> pClims, DateTime pAt)? onState;

  var _data = const OnectaData();
  var _clims = <OnectaClim>[];

  /// Unités dont la liste des réglages de ventilation est déjà au journal détaillé.
  final _fanLogged = <String>{};
  DateTime? _lastPoll;
  DateTime? _lastCommand;
  String? _error;
  var _busy = false;

  /// Identifiant et secret de l'application Daikin sont saisis.
  bool get hasCredentials => _data.credentials != null;

  /// Le compte est connecté : des jetons sont gardés.
  bool get connected => _data.tokens != null;

  /// Une connexion a été lancée dans le navigateur et n'est pas revenue.
  bool get waitingForLogin => _data.pendingState != null;

  String? get clientId => _data.credentials?.clientId;
  List<OnectaClim> get clims => List.unmodifiable(_clims);
  DateTime? get lastPoll => _lastPoll;

  /// Temps à attendre avant qu'une lecture ait un sens : après une lecture ou une commande récente,
  /// l'état serait le même ou l'ancien. Nul quand on peut relire.
  Duration get refreshWait {
    final vNow = _clock();
    var rWait = Duration.zero;
    for (final (vFrom, vGap) in [(_lastPoll, onectaReadGap), (_lastCommand, onectaCommandQuiet)]) {
      final vLeft = vFrom == null ? Duration.zero : vGap - vNow.difference(vFrom);
      if (vLeft > rWait) {
        rWait = vLeft;
      }
    }

    return rWait;
  }

  String? get error => _error;
  bool get busy => _busy;

  /// Requêtes faites aujourd'hui, sur [OnectaBudget.limit].
  int get usedToday => _data.budget.usedOn(_clock());

  /// Écart minimal entre deux lectures automatiques, en minutes.
  int get pollMinutes => _data.pollMinutes;

  /// Consigne du bouton « Allumer à … », réglable (21 °C au départ).
  double get quickSetpoint => _data.quickSetpoint;

  /// Règle la consigne du bouton, ramenée à un demi-degré entre [quickSetpointMin] et
  /// [quickSetpointMax].
  Future<void> setQuickSetpoint(double pValue) async {
    final vSnapped = ((pValue.clamp(quickSetpointMin, quickSetpointMax)) * 2).round() / 2;
    await _save(_data.copyWith(quickSetpoint: vSnapped));
  }

  /// Capteurs choisis pour les clims du compte, par clé de clim.
  Map<String, String> get sensorLinks => Map.unmodifiable(_data.sensorLinks);

  /// Relie une clim du compte au capteur de sa pièce, ou la délie avec null.
  Future<void> linkSensor(OnectaClim pClim, String? pSensorName) async {
    final vLinks = Map.of(_data.sensorLinks);
    if (pSensorName == null) {
      vLinks.remove(pClim.key);
    } else {
      vLinks[pClim.key] = pSensorName;
    }
    await _save(_data.copyWith(sensorLinks: vLinks));
  }

  Future<void> setPollMinutes(int pMinutes) async {
    if (OnectaData.pollChoices.contains(pMinutes)) {
      await _save(_data.copyWith(pollMinutes: pMinutes));
    }
  }

  Future<void> load() async {
    _data = await _store.load();
    _clims = List.of(_data.clims);
    _lastPoll = _data.lastPoll;
    notifyListeners();
  }

  Future<void> _save(OnectaData pData) async {
    _data = pData;
    await _store.save(pData);
    notifyListeners();
  }

  /// Enregistre l'identifiant et le secret ; une autre application invalide la connexion en cours.
  Future<void> saveCredentials(String pClientId, String pClientSecret) async {
    final vId = pClientId.trim();
    final vSecret = pClientSecret.trim();
    if (vId.isEmpty || vSecret.isEmpty) {
      return;
    }
    _clims = [];
    _error = null;
    await _save(
      OnectaData(
        credentials: OnectaCredentials(clientId: vId, clientSecret: vSecret),
        budget: _data.budget,
        sensorLinks: _data.sensorLinks,
      ),
    );
    await detail?.note('onecta', 'identifiants enregistrés');
  }

  /// Valeur `state` aléatoire gardée sur le disque : le retour du navigateur peut arriver après un
  /// redémarrage de l'appli.
  String _newState() {
    final vBytes = List<int>.generate(16, (_) => _random.nextInt(256));

    return vBytes.map((pByte) => pByte.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Adresse de la page de connexion à ouvrir dans le navigateur ; null sans identifiants.
  Future<Uri?> beginLogin() async {
    final vCredentials = _data.credentials;
    if (vCredentials == null) {
      return null;
    }
    final vState = _newState();
    _error = null;
    await _save(_data.copyWith(pendingState: vState));
    await detail?.note('onecta', 'connexion lancée dans le navigateur');

    return onectaAuthorizeUri(vCredentials.clientId, vState);
  }

  /// Traite un lien reçu par l'appli. Vrai quand c'était le retour d'une connexion lancée ici.
  Future<bool> handleLink(String? pLink) async {
    final vBack = parseOnectaCallback(pLink);
    final vPending = _data.pendingState;
    if (vBack == null || vPending == null || vBack.state != vPending) {
      return false;
    }
    await _save(_data.copyWith(dropPending: true));
    final vCredentials = _data.credentials;
    if (vBack.code == null || vCredentials == null) {
      _error = 'connexion refusée par Daikin';
      await detail?.note('onecta', 'retour de connexion sans code');
      notifyListeners();

      return true;
    }
    try {
      final vTokens = await _link.exchangeCode(vCredentials, vBack.code!);
      await _save(_data.copyWith(tokens: vTokens));
      await detail?.note('onecta', 'compte connecté');
      await refreshClims(pForce: true);
    } on OnectaException catch (pError) {
      _error = pError.reason;
      await detail?.note('onecta', 'échange du code : ${pError.reason}');
      notifyListeners();
    }

    return true;
  }

  /// Jeton d'accès valide, renouvelé si besoin. Null quand il faut se reconnecter.
  Future<String?> _accessToken() async {
    final vTokens = _data.tokens;
    final vCredentials = _data.credentials;
    if (vTokens == null || vCredentials == null) {
      return null;
    }
    if (!vTokens.isExpired(_clock())) {
      return vTokens.access;
    }
    if (!_data.budget.canPoll(_clock())) {
      throw const OnectaException('limite de requêtes du jour presque atteinte', rateLimited: true);
    }
    await _save(_data.copyWith(budget: _data.budget.spend(_clock())));
    final vFresh = await _link.refresh(vCredentials, vTokens.refresh);
    await _save(_data.copyWith(tokens: vFresh));

    return vFresh.access;
  }

  Future<void> _lostAccess(OnectaException pError) async {
    _error = pError.reason;
    if (pError.unauthorized) {
      await _save(_data.copyWith(dropTokens: true, dropClims: true));
      _clims = [];
      _error = '${pError.reason} : reconnecte le compte';
    }
    await detail?.note('onecta', _error!);
    notifyListeners();
  }

  /// Lecture du service d'arrière-plan. Sans [pForPlan] : seulement si une clim en ligne est allumée
  /// d'après le dernier état connu, et au plus toutes les [onectaBackgroundGap] (le double la nuit),
  /// pour suivre les heures de marche appli fermée. Avec [pForPlan] (le plan a des pièces sur des clims
  /// du cloud) : même clim éteinte, toutes les [onectaPlanGap], pour que le plan garde l'état et la
  /// température de pièce des clims quand le téléphone est loin des capteurs. Renvoie vrai si une
  /// lecture a été demandée.
  Future<bool> refreshIfActive({bool pForPlan = false}) async {
    final vLast = _lastPoll;
    final vActive = _clims.any((pClim) => pClim.on && pClim.online);
    if (!connected || !(vActive || pForPlan)) {
      return false;
    }
    final vGap = pForPlan ? onectaPlanGapAt(_clock()) : onectaBackgroundGapAt(_clock());
    if (vLast != null && _clock().difference(vLast) < vGap) {
      return false;
    }
    await refreshClims(pForce: true);

    return true;
  }

  /// Relit l'état des climatisations. Sans [pForce], rien n'est demandé avant l'écart réglé ([pollMinutes]).
  Future<void> refreshClims({bool pForce = false}) async {
    final vLast = _lastPoll;
    final vCommand = _lastCommand;
    if (_busy ||
        !connected ||
        (vCommand != null && _clock().difference(vCommand) < onectaCommandQuiet) ||
        (!pForce &&
            vLast != null &&
            _clock().difference(vLast) < Duration(minutes: _data.pollMinutes))) {
      return;
    }
    if (!_data.budget.canPoll(_clock())) {
      _error = 'limite de requêtes du jour presque atteinte, lecture reportée à demain';
      notifyListeners();

      return;
    }
    _busy = true;
    notifyListeners();
    try {
      final vToken = await _accessToken();
      if (vToken == null) {
        return;
      }
      await _save(_data.copyWith(budget: _data.budget.spend(_clock())));
      final vPrevious = _clims;
      final vPreviousPoll = _lastPoll;
      _clims = await _link.devices(vToken);
      _lastPoll = _clock();
      _error = null;
      await _save(_data.copyWith(clims: _clims, lastPoll: _lastPoll));
      await detail?.note(
        'onecta',
        '${_clims.length} climatisation(s) lue(s), requêtes du jour : $usedToday sur ${OnectaBudget.limit}',
      );
      for (final vClim in _clims) {
        await detail?.note('onecta', onectaReadSummary(vClim));
        final vFan = vClim.fanInfo;
        // Une seule fois par unité et par lancement : la liste est longue et ne change pas
        if (vFan != null && _fanLogged.add(vClim.name)) {
          for (final vLine in onectaFanLines(vFan)) {
            await detail?.note('onecta', '${vClim.name} : ventilateur et flux d\'air : $vLine');
          }
        }
      }
      await _noteExternalChanges(vPrevious, vPreviousPoll);
      await onRead?.call(_clims, _lastPoll!);
      await onState?.call(_clims, _lastPoll!);
    } on OnectaException catch (pError) {
      await _lostAccess(pError);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Au-delà de cet écart depuis la lecture précédente, un écart d'état n'est plus attribué à un
  /// geste fait hors de l'appli : trop de choses ont pu se passer entre-temps.
  static const _externalMaxGap = Duration(minutes: 30);

  /// Note un changement venu de l'extérieur (télécommande, appli de Daikin, bouton de l'unité) : un
  /// réglage différent de la lecture précédente sans commande de l'appli ni du service d'arrière-plan
  /// depuis cette lecture. L'historique le garde (source « hors de l'appli »), et le plan laisse la
  /// clim tranquille comme après un geste manuel.
  Future<void> _noteExternalChanges(List<OnectaClim> pBefore, DateTime? pBeforePoll) async {
    final vNow = _clock();
    if (pBefore.isEmpty || pBeforePoll == null || vNow.difference(pBeforePoll) > _externalMaxGap) {
      return;
    }
    final vWindow = vNow.difference(pBeforePoll) + const Duration(minutes: 1);
    for (final vAfter in _clims) {
      OnectaClim? vBefore;
      for (final vOld in pBefore) {
        if (vOld.key == vAfter.key) {
          vBefore = vOld;
        }
      }
      final vChange = vBefore == null ? null : onectaChangeText(vBefore, vAfter);
      if (vChange == null) {
        continue;
      }
      final vLabel = 'clim ${vAfter.name}';
      if (await commands?.hasRecent(vLabel, vWindow) ?? false) {
        continue;
      }
      await detail?.note('onecta', '$vLabel : $vChange (hors de l\'appli)');
      await commands?.add(CommandKind.ac, '$vLabel : $vChange', pSource: CommandSource.external);
    }
  }

  /// Envoie une commande ; vrai si Daikin l'a acceptée. L'état affiché est changé sur place : Daikin
  /// met une à deux minutes à le refléter, relire tout de suite donnerait l'ancien.
  Future<bool> _command(
    OnectaClim pClim,
    OnectaCommand? pCommand,
    OnectaClim Function(OnectaClim) pAfter, {
    required String pText,
    CommandSource pSource = CommandSource.manual,
  }) async {
    if (pCommand == null || !connected || (readOnly?.on ?? false)) {
      return false;
    }
    if (!_data.budget.canCommand(_clock())) {
      _error = 'limite de requêtes du jour atteinte, commande reportée à demain';
      notifyListeners();

      return false;
    }
    // L'écran change tout de suite : Daikin met plusieurs secondes à répondre. Si la commande
    // échoue, l'état d'avant revient.
    final vBefore = _clims;
    _clims = [for (final vClim in _clims) vClim.key == pClim.key ? pAfter(vClim) : vClim];
    notifyListeners();
    try {
      final vToken = await _accessToken();
      if (vToken == null) {
        _clims = vBefore;
        notifyListeners();

        return false;
      }
      await _save(_data.copyWith(budget: _data.budget.spend(_clock())));
      await _link.send(vToken, pClim, pCommand);
      _lastCommand = _clock();
      _error = null;
      await _save(_data.copyWith(clims: _clims));
      await detail?.note(
        'onecta',
        '${pClim.name} : ${pCommand.characteristic} envoyé, requêtes du jour : $usedToday sur ${OnectaBudget.limit}${_why == null ? '' : ', raison : $_why'}',
      );
      await commands?.add(
        CommandKind.ac,
        'clim ${pClim.name} : $pText${_why == null ? '' : ' ($_why)'}',
        pSource: pSource,
      );
      await onState?.call(_clims, _clock());

      return true;
    } on OnectaException catch (pError) {
      // Une connexion perdue vide déjà la liste ; sinon on remet l'état d'avant la commande
      if (!pError.unauthorized) {
        _clims = vBefore;
      }
      await _lostAccess(pError);

      return false;
    }
  }

  Future<bool> setPower(
    OnectaClim pClim, {
    required bool pOn,
    CommandSource pSource = CommandSource.manual,
  }) => _command(
    pClim,
    onectaPower(pOn: pOn),
    (pNext) => pNext.copyWith(on: pOn),
    pText: pOn ? 'marche' : 'arrêt',
    pSource: pSource,
  );

  Future<bool> setMode(
    OnectaClim pClim,
    OnectaMode pMode, {
    CommandSource pSource = CommandSource.manual,
  }) => _command(
    pClim,
    onectaModeCommand(pMode),
    (pNext) => pNext.copyWith(mode: pMode),
    pText: 'mode ${onectaModeText(pMode)}',
    pSource: pSource,
  );

  /// Remplace les réglages de ventilation du mode en cours après une commande réussie à l'écran.
  OnectaClim _withFan(OnectaClim pClim, OnectaFanSettings Function(OnectaFanSettings) pChange) {
    final vKey = pClim.mode?.api;
    final vOld = vKey == null ? null : pClim.fan[vKey];
    if (vKey == null || vOld == null) {
      return pClim;
    }

    return pClim.copyWith(fan: {...pClim.fan, vKey: pChange(vOld)});
  }

  /// Mode de vitesse du ventilateur (auto, silence, fixe), pour le mode en cours de l'unité.
  Future<bool> setFanSpeed(
    OnectaClim pClim,
    String pValue, {
    CommandSource pSource = CommandSource.manual,
  }) {
    final vMode = pClim.mode;
    if (vMode == null || !(pClim.fan[vMode.api]?.speed?.settable ?? false)) {
      return Future.value(false);
    }

    return _command(
      pClim,
      onectaFanSpeedCommand(vMode, pValue),
      (pNext) => _withFan(pNext, (pOld) => pOld.copyWith(speed: pValue)),
      pText: 'ventilateur $pValue',
      pSource: pSource,
    );
  }

  /// Niveau du mode fixe du ventilateur.
  Future<bool> setFanLevel(
    OnectaClim pClim,
    int pLevel, {
    CommandSource pSource = CommandSource.manual,
  }) {
    final vMode = pClim.mode;
    final vLevel = vMode == null ? null : pClim.fan[vMode.api]?.level;
    if (vMode == null || vLevel == null || !vLevel.settable) {
      return Future.value(false);
    }
    final vClamped = pLevel.clamp(vLevel.min, vLevel.max);

    return _command(
      pClim,
      onectaFanLevelCommand(vMode, vClamped),
      (pNext) => _withFan(pNext, (pOld) => pOld.copyWith(level: vClamped)),
      pText: 'ventilateur niveau $vClamped',
      pSource: pSource,
    );
  }

  /// Sens du flux d'air : horizontal ou vertical, pour le mode en cours de l'unité.
  Future<bool> setFanDirection(
    OnectaClim pClim,
    String pValue, {
    required bool pHorizontal,
    CommandSource pSource = CommandSource.manual,
  }) {
    final vMode = pClim.mode;
    final vSettings = vMode == null ? null : pClim.fan[vMode.api];
    final vChoice = pHorizontal ? vSettings?.horizontal : vSettings?.vertical;
    if (vMode == null || vChoice == null || !vChoice.settable) {
      return Future.value(false);
    }

    return _command(
      pClim,
      onectaFanDirectionCommand(vMode, pValue, pHorizontal: pHorizontal),
      (pNext) => _withFan(
        pNext,
        (pOld) => pHorizontal ? pOld.copyWith(horizontal: pValue) : pOld.copyWith(vertical: pValue),
      ),
      pText: 'flux d\'air ${pHorizontal ? 'horizontal' : 'vertical'} $pValue',
      pSource: pSource,
    );
  }

  Future<bool> setSetpoint(
    OnectaClim pClim,
    double pValue, {
    CommandSource pSource = CommandSource.manual,
  }) {
    final vMode = pClim.mode;
    if (vMode == null) {
      return Future.value(false);
    }

    return _command(
      pClim,
      onectaSetpointCommand(pClim, vMode, pValue),
      (pNext) => pNext.copyWith(setpoint: snapSetpoint(pClim, pValue)),
      pText: 'consigne ${snapSetpoint(pClim, pValue).toStringAsFixed(1).replaceAll('.', ',')} °C',
      pSource: pSource,
    );
  }

  /// Met la clim dans l'état voulu en n'envoyant que ce qui change : marche, mode puis consigne,
  /// chacune seulement si elle diffère déjà de l'état connu. Renvoie le nombre de commandes
  /// envoyées, ou null si l'une a été refusée (les suivantes ne partent pas).
  Future<int?> apply(
    OnectaClim pClim, {
    bool? pOn,
    OnectaMode? pMode,
    double? pSetpoint,
    CommandSource pSource = CommandSource.manual,
    String? pWhy,
  }) async {
    _why = pWhy;
    try {
      return await _apply(pClim, pOn, pMode, pSetpoint, pSource);
    } finally {
      _why = null;
    }
  }

  Future<int?> _apply(
    OnectaClim pClim,
    bool? pOn,
    OnectaMode? pMode,
    double? pSetpoint,
    CommandSource pSource,
  ) async {
    var vSent = 0;
    OnectaClim now() => _clims.firstWhere((pItem) => pItem.key == pClim.key, orElse: () => pClim);
    if (pOn != null && now().on != pOn) {
      if (!await setPower(now(), pOn: pOn, pSource: pSource)) {
        return null;
      }
      vSent++;
    }
    if (pMode != null && now().mode != pMode) {
      if (!await setMode(now(), pMode, pSource: pSource)) {
        return null;
      }
      vSent++;
    }
    if (pSetpoint != null && now().setpoint != snapSetpoint(now(), pSetpoint)) {
      if (!await setSetpoint(now(), pSetpoint, pSource: pSource)) {
        return null;
      }
      vSent++;
    }

    return vSent;
  }

  /// Éteint les clims en ligne allumées d'après le dernier état connu. Renvoie le nombre de
  /// commandes envoyées.
  Future<int> switchOffAll() async {
    var vSent = 0;
    for (final vClim in List.of(_clims)) {
      if (vClim.on && vClim.online && await setPower(vClim, pOn: false)) {
        vSent++;
      }
    }

    return vSent;
  }

  /// Oublie les jetons, pas l'identifiant ni le secret.
  Future<void> logout() async {
    _clims = [];
    _lastPoll = null;
    _error = null;
    await _save(_data.copyWith(dropTokens: true, dropPending: true, dropClims: true));
  }

  /// Oublie tout le compte, secret compris.
  Future<void> forget() async {
    _clims = [];
    _lastPoll = null;
    _error = null;
    await _save(
      OnectaData(
        budget: _data.budget,
        pollMinutes: _data.pollMinutes,
        quickSetpoint: _data.quickSetpoint,
        sensorLinks: _data.sensorLinks,
      ),
    );
  }
}
