import 'package:flutter/foundation.dart';

import '../logic/ac_units.dart';
import '../logic/daikin.dart';
import '../logic/heating_costs.dart';
import '../logic/host_mask.dart';
import '../logic/house_timeline.dart';
import '../logic/onecta_account.dart' show onectaRunGap;
import '../net/daikin_link.dart';
import '../storage/ac_runs_store.dart';
import 'access_controls.dart';
import '../storage/ac_store.dart';
import '../storage/detail_log.dart';
import '../logic/command_history.dart';
import 'command_log.dart';

/// Ce qui empêche d'ajouter une climatisation.
enum AddProblem { notPrivate, alreadyKnown, unreachable }

/// Dernier état connu d'une climatisation : lu, ou injoignable.
class AcStatus {
  const AcStatus.read(DaikinState this.state) : failed = false;

  const AcStatus.failed() : state = null, failed = true;

  final DaikinState? state;
  final bool failed;
}

/// Une commande aussi récente que cela, dans le journal partagé, explique un changement : il vient
/// de l'appli ou du service d'arrière-plan.
const externalWindow = Duration(minutes: 3);

/// Climatisations de la maison, leur état et leurs commandes.
class AcController extends ChangeNotifier {
  AcController(
    this._store,
    this._link, {
    AcRunsStore? runsStore,
    DateTime Function() clock = DateTime.now,
    this.detail,
    this.readOnly,
    this.commands,
  }) : _runsStore = runsStore ?? MemoryAcRunsStore(),
       _clock = clock;

  final AcStore _store;
  final DaikinLink _link;
  final AcRunsStore _runsStore;
  final DateTime Function() _clock;

  /// Journal détaillé : ajouts, essais et échecs de lecture ou de commande.
  final DetailLog? detail;

  /// Lecture seule : les commandes manuelles sont refusées ; le plan, lui, continue d'appliquer ses
  /// réglages par [apply].
  final ReadOnlyController? readOnly;

  /// Historique des commandes, toujours tenu.
  final CommandLog? commands;
  var _runs = const AcRuns();
  var _cloudUnits = <AcUnit>[];
  List<AcUnit> _units = [];
  final _status = <String, AcStatus>{};

  /// Clims dont la prochaine lecture suit une commande de cette appli : ce n'est pas un changement
  /// venu de l'extérieur.
  final _ownWrite = <String>{};
  final _externalAt = <String, DateTime>{};

  List<AcUnit> get units => List.unmodifiable(_units);

  /// Heures de marche relevées de chaque clim et réglages de coût.
  AcRuns get runs => _runs;

  /// Les clims locales et celles du cloud Onecta, pour les heures de marche et les coûts. Les
  /// commandes et les lectures ne passent que par [units].
  List<AcUnit> get reportUnits => [..._units, ..._cloudUnits];

  AcStatus? statusOf(String pHost) => _status[pHost];

  final _readAt = <String, DateTime>{};

  /// Heure de la dernière lecture réussie d'une clim ; null avant la première.
  DateTime? readAtOf(String pHost) => _readAt[pHost];

  /// Dernier changement constaté sur [pHost] sans que l'appli l'ait commandé (télécommande, appli
  /// du constructeur, bouton de l'appareil), null s'il n'y en a pas eu depuis le démarrage.
  DateTime? externalChangeAt(String pHost) => _externalAt[pHost];

  /// Réglages lus de chaque climatisation déjà interrogée ; null quand elle n'a pas répondu.
  Map<String, DaikinControl?> get controls => {
    for (final vEntry in _status.entries) vEntry.key: vEntry.value.state?.control,
  };

  /// Adresses des modules qui répondent sur le réseau de la maison.
  Stream<String> discover() async* {
    try {
      yield* _link.discover();
    } on Object catch (pError) {
      await _note('recherche en échec : ${pError.runtimeType}');
      rethrow;
    }
  }

  Future<void> _note(String pMessage) async {
    try {
      await detail?.note('clim', pMessage);
    } on Object {
      // Le journal ne doit jamais bloquer une clim
    }
  }

  /// Une commande qui a abouti, pour la chronologie de la maison.
  Future<void> _event(String pMessage) async {
    try {
      await detail?.note(eventTopic, pMessage);
    } on Object {
      // Le journal ne doit jamais bloquer une clim
    }
  }

  Future<void> load() async {
    _runs = await _runsStore.load();
    _units = await _store.load();
    notifyListeners();
  }

  /// Lit l'état de chaque climatisation, l'une après l'autre : un module ne tient que quelques
  /// connexions à la fois.
  Future<void> refresh() async {
    for (final vUnit in _units) {
      await _read(vUnit.host);
    }
    await _recordRuns();
    notifyListeners();
  }

  /// Note l'état de marche de chaque clim qui a répondu.
  Future<void> _recordRuns() async {
    final vNow = _clock();
    var vNext = _runs;
    for (final vUnit in _units) {
      final vControl = _status[vUnit.host]?.state?.control;
      if (vControl != null) {
        vNext = vNext.record(vUnit.host, vNow, pOn: vControl.power);
      }
    }
    if (!identical(vNext, _runs)) {
      _runs = vNext;
      await _runsStore.save(_runs);
    }
  }

  /// Note l'état de marche des clims du cloud Onecta ([pStates] : unité et marche). Le cloud n'est lu
  /// qu'à l'ouverture de l'écran ou après une commande : l'écart toléré entre deux relevés est donc
  /// [onectaRunGap], et les heures qui en sortent sont une estimation.
  Future<void> recordCloud(List<(AcUnit, bool)> pStates, DateTime pAt) async {
    _cloudUnits = [for (final vState in pStates) vState.$1];
    var vNext = _runs;
    for (final vState in pStates) {
      vNext = vNext.record(vState.$1.host, pAt, pOn: vState.$2, pMaxGap: onectaRunGap);
    }
    if (!identical(vNext, _runs)) {
      _runs = vNext;
      await _runsStore.save(_runs);
    }
    notifyListeners();
  }

  /// Range la puissance de chaque clim (kW), le tarif de la maison (prix du kWh, heures creuses,
  /// fournisseur, abonnement) et le budget mensuel, tous facultatifs.
  Future<void> setHeating({
    required Map<String, double> pKwByHost,
    required double? pPricePerKwh,
    required double? pMonthlyBudget,
    OffPeak? pOffPeak,
    double? pOffPeakPrice,
    String? pProvider,
    double? pMonthlyFee,
  }) async {
    _runs = _runs.withSettings(
      pKwByHost: pKwByHost,
      pPricePerKwh: pPricePerKwh,
      pMonthlyBudget: pMonthlyBudget,
      pOffPeak: pOffPeak,
      pOffPeakPrice: pOffPeakPrice,
      pProvider: pProvider,
      pMonthlyFee: pMonthlyFee,
    );
    await _runsStore.save(_runs);
    notifyListeners();
  }

  /// Range la facture d'électricité réelle d'un mois (`aaaa-mm`), ou la retire avec null.
  Future<void> setBill(String pMonth, double? pAmount) async {
    _runs = _runs.withBill(pMonth, pAmount);
    await _runsStore.save(_runs);
    notifyListeners();
  }

  Future<void> _read(String pHost) async {
    final vBefore = _controlOf(pHost);
    final vOwn = _ownWrite.remove(pHost);
    try {
      _status[pHost] = AcStatus.read(await _link.read(pHost));
      _readAt[pHost] = _clock();
    } on DaikinException catch (pError) {
      _status[pHost] = const AcStatus.failed();
      await _note('lecture de ${maskHost(pHost)} impossible : ${pError.reason}');

      return;
    }
    final vAfter = _controlOf(pHost);
    if (!vOwn && vBefore != null && vAfter != null) {
      final vChange = acChangeText(vBefore, vAfter);
      if (vChange != null) {
        await _noteExternal(pHost, vChange);
      }
    }
  }

  /// Un changement que l'appli n'a pas commandé. Le service d'arrière-plan commande les mêmes
  /// clims : une commande récente du journal partagé l'explique.
  Future<void> _noteExternal(String pHost, String pChange) async {
    final vLabel = 'clim ${maskHost(pHost)}';
    if (await commands?.hasRecent(vLabel, externalWindow) ?? false) {
      return;
    }
    _externalAt[pHost] = _clock();
    await _event('$vLabel : $pChange (hors de l\'appli)');
    await commands?.add(CommandKind.ac, '$vLabel : $pChange', pSource: CommandSource.external);
  }

  /// Essaie un module sans l'ajouter : lit son identité puis son état, et dit lequel des deux
  /// échoue. Sert à savoir si un nouveau modèle de module répond comme les autres.
  Future<ModuleProbe> probe(String pHost) async {
    final vHost = pHost.trim();
    if (!isPrivateAddress(vHost)) {
      const vReason = 'adresse hors du réseau de la maison';
      await _note('essai ${maskHost(vHost)} refusé : $vReason');

      return const ModuleProbe(identityProblem: vReason, stateProblem: vReason);
    }
    String? vName;
    String? vIdentityProblem;
    String? vStateProblem;
    try {
      vName = (await _link.info(vHost)).name;
    } on Object catch (pError) {
      vIdentityProblem = _reason(pError);
    }
    try {
      await _link.read(vHost);
    } on Object catch (pError) {
      vStateProblem = _reason(pError);
    }

    await _note(
      'essai ${maskHost(vHost)} : identité ${vIdentityProblem ?? 'ok'}, '
      'état ${vStateProblem ?? 'ok'}',
    );

    return ModuleProbe(name: vName, identityProblem: vIdentityProblem, stateProblem: vStateProblem);
  }

  static String _reason(Object pError) =>
      pError is DaikinException ? pError.reason : pError.runtimeType.toString();

  /// Ajoute la climatisation qui répond à cette adresse, sous le nom que son module donne (ou
  /// [pName] si l'utilisateur en a choisi un). Renvoie le motif du refus, null si c'est fait.
  Future<AddProblem?> add(String pHost, {String? pName}) async {
    final vHost = pHost.trim();
    if (!isPrivateAddress(vHost)) {
      await _note('ajout refusé : adresse hors du réseau de la maison');
      return AddProblem.notPrivate;
    }
    if (_units.any((pUnit) => pUnit.host == vHost)) {
      await _note('ajout de ${maskHost(vHost)} : déjà dans la liste');
      return AddProblem.alreadyKnown;
    }
    final DaikinInfo vInfo;
    try {
      vInfo = await _link.info(vHost);
    } on DaikinException catch (pError) {
      await _note('ajout de ${maskHost(vHost)} refusé : ${pError.reason}');
      return AddProblem.unreachable;
    }
    await _note('ajout de ${maskHost(vHost)} : module « ${vInfo.name} » ajouté');
    final vName = (pName?.trim().isNotEmpty ?? false) ? pName!.trim() : vInfo.name;
    _units = [..._units, AcUnit(name: vName.isEmpty ? vHost : vName, host: vHost)];
    await _store.save(_units);
    await _read(vHost);
    notifyListeners();

    return null;
  }

  Future<void> remove(String pHost) async {
    _units = [
      for (final vUnit in _units)
        if (vUnit.host != pHost) vUnit,
    ];
    _status.remove(pHost);
    await _store.save(_units);
    notifyListeners();
  }

  /// Relie la climatisation au capteur de sa pièce, ou la délie avec null.
  Future<void> linkSensor(String pHost, String? pSensorName) async {
    _units = [
      for (final vUnit in _units) vUnit.host == pHost ? vUnit.withSensor(pSensorName) : vUnit,
    ];
    await _store.save(_units);
    notifyListeners();
  }

  /// Envoie les nouveaux réglages puis relit l'appareil. Renvoie false si l'appareil ne répond pas
  /// ou refuse.
  Future<bool> _send(
    String pHost,
    DaikinControl? pControl, {
    CommandSource pSource = CommandSource.manual,
    String? pWhy,
  }) async {
    if (pControl == null) {
      return false;
    }
    final vBefore = _controlOf(pHost);
    try {
      await _link.write(pHost, pControl);
    } on DaikinException catch (pError) {
      await _note('commande vers ${maskHost(pHost)} refusée : ${pError.reason}');
      return false;
    } finally {
      _ownWrite.add(pHost);
      await _read(pHost);
      notifyListeners();
    }
    final vChange = acChangeText(vBefore, pControl);
    if (vChange != null) {
      final vWhy = pWhy == null ? '' : ' ($pWhy)';
      await _event('clim ${maskHost(pHost)} : $vChange$vWhy');
      await commands?.add(
        CommandKind.ac,
        'clim ${maskHost(pHost)} : $vChange$vWhy',
        pSource: pSource,
      );
    }

    return true;
  }

  /// Envoie des réglages déjà calculés, par exemple ceux du plan. Renvoie false si l'appareil ne
  /// répond pas ou refuse.
  Future<bool> apply(String pHost, DaikinControl pControl, {String? pWhy}) =>
      _send(pHost, pControl, pSource: CommandSource.plan, pWhy: pWhy);

  DaikinControl? _controlOf(String pHost) => _status[pHost]?.state?.control;

  Future<bool> setPower(String pHost, {required bool pOn}) =>
      _manual(pHost, _controlOf(pHost)?.copyWith(power: pOn));

  Future<bool> setMode(String pHost, DaikinMode pMode) =>
      _manual(pHost, _controlOf(pHost)?.withMode(pMode));

  Future<bool> setSetpoint(String pHost, double pDegrees) =>
      _manual(pHost, _controlOf(pHost)?.withSetpoint(pDegrees));

  Future<bool> _manual(String pHost, DaikinControl? pControl) async =>
      (readOnly?.on ?? false) ? false : _send(pHost, pControl);
}
