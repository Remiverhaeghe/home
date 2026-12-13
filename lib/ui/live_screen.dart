import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../background/background_control.dart';
import '../ble/tp357_link.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/pending_readings.dart';
import '../logic/reading.dart';
import '../logic/tp357.dart';
import '../logic/tp357s.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';
import '../storage/detail_log.dart';
import 'action_label.dart';
import 'diagnostic_screen.dart';
import 'history_fetch_all_section.dart';
import 'history_fetch_section.dart';
import 'theme.dart';
import 'units_scope.dart';

/// Capteurs TP357 à portée : on en choisit un, et ses mesures en direct s'ajoutent à ses relevés
/// tant que l'écran reste ouvert.
class LiveScreen extends StatefulWidget {
  const LiveScreen({
    super.key,
    required this.link,
    required this.controller,
    this.background,
    this.files,
    this.detail,
  });

  final Tp357Link link;
  final SensorsController controller;

  /// Relevé en arrière-plan : l'interrupteur n'apparaît que si le service et ses fichiers sont fournis.
  final BackgroundControl? background;
  final BackgroundFiles? files;

  /// Journal détaillé : chaque démarrage ou arrêt du relevé en arrière-plan y est noté.
  final DetailLog? detail;

  @override
  State<LiveScreen> createState() => _LiveScreenState();
}

class _LiveScreenState extends State<LiveScreen> {
  final _devices = <Tp357Device>[];
  StreamSubscription<Tp357Device>? _scan;
  StreamSubscription<TempHumidity>? _live;
  Tp357Device? _followed;
  TempHumidity? _current;
  bool _failed = false;
  var _followedInBackground = <FollowedDevice>[];

  @override
  void initState() {
    super.initState();
    unawaited(_loadFollowed());
    _scan = widget.link.scan().listen(
      (pDevice) => setState(() => _devices.add(pDevice)),
      onError: (Object _) => setState(() => _failed = true),
    );
  }

  @override
  void dispose() {
    unawaited(_scan?.cancel());
    unawaited(_live?.cancel());
    super.dispose();
  }

  Future<void> _loadFollowed() async {
    final vFiles = widget.files;
    if (vFiles == null) {
      return;
    }
    final vFollowed = await vFiles.loadFollowed();
    if (mounted) {
      setState(() => _followedInBackground = vFollowed);
    }
  }

  /// Ajoute ou retire le capteur de ceux que le service relève, et démarre ou arrête le service.
  Future<void> _setBackground(Tp357Device pDevice, {required bool pOn}) async {
    await _applyFollowed([
      for (final vDevice in _followedInBackground)
        if (vDevice.id != pDevice.id) vDevice,
      if (pOn) FollowedDevice(id: pDevice.id, name: pDevice.name),
    ], pStart: pOn);
  }

  /// Suit tous les capteurs à portée d'un coup, ou n'en suit plus aucun.
  Future<void> _setAllBackground({required bool pOn}) => _applyFollowed(
    pOn
        ? [
            ..._followedInBackground,
            for (final vDevice in _devices)
              if (!_followedInBackground.any((pKnown) => pKnown.id == vDevice.id))
                FollowedDevice(id: vDevice.id, name: vDevice.name),
          ]
        : const [],
    pStart: pOn,
  );

  /// Enregistre la liste suivie, puis démarre ou arrête le service. Chaque étape va au journal.
  Future<void> _applyFollowed(List<FollowedDevice> pNext, {required bool pStart}) async {
    final vFiles = widget.files!;
    final vBackground = widget.background!;
    final vTexts = AppLocalizations.of(context);
    final vDetail = widget.detail;
    await vDetail?.note(
      'service',
      'demande : ${pNext.length} capteur(s) suivi(s) en arrière-plan '
          '(avant : ${_followedInBackground.length})',
    );
    if (pStart && pNext.isNotEmpty) {
      final vStarted = await vBackground.start(
        pTitle: vTexts.backgroundNotificationTitle,
        pText: vTexts.backgroundNotificationText,
      );
      await vDetail?.note('service', vStarted ? 'service démarré' : 'démarrage refusé');
      if (!vStarted) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(vTexts.backgroundDenied)));
        }
        return;
      }
    }
    await vFiles.saveFollowed(pNext);
    if (pNext.isEmpty) {
      await vBackground.stop();
      await vDetail?.note('service', 'service arrêté : plus aucun capteur suivi');
    }
    if (mounted) {
      setState(() => _followedInBackground = pNext);
    }
  }

  void _follow(Tp357Device pDevice) {
    unawaited(_live?.cancel());
    setState(() {
      _followed = pDevice;
      _current = null;
      _failed = false;
    });
    _live = widget.link.live(pDevice.id).listen((pValue) {
      setState(() => _current = pValue);
      unawaited(
        widget.controller.addLiveReading(
          pDevice.name,
          Reading(at: DateTime.now(), temp: pValue.temp, humidity: pValue.humidity),
        ),
      );
    }, onError: (Object _) => setState(() => _failed = true));
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vColors = HomeColors.of(pContext);
    final vTheme = Theme.of(pContext).textTheme;
    final vNumber = NumberFormat('0.0', Localizations.localeOf(pContext).toString());
    final vUnits = UnitsScope.of(pContext);
    final vFollowed = _followed;
    final vCurrent = _current;

    return Scaffold(
      appBar: AppBar(title: Text(vTexts.liveTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.background != null && widget.files != null) ...[
            Card(
              child: SwitchListTile(
                key: const Key('background-all'),
                title: Text(vTexts.backgroundAll),
                subtitle: Text(
                  _followedInBackground.isEmpty
                      ? vTexts.backgroundAllOff
                      : vTexts.backgroundAllOn(_followedInBackground.length),
                ),
                value: _followedInBackground.isNotEmpty,
                onChanged: (pOn) => _setAllBackground(pOn: pOn),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (_failed) ...[
            Text(
              vTexts.bluetoothError,
              style: TextStyle(color: Theme.of(pContext).colorScheme.error),
            ),
            const SizedBox(height: 16),
          ],
          if (vFollowed != null) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(vTexts.liveFollowing(vFollowed.name), style: vTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (vCurrent == null)
                      Text(vTexts.liveWaiting)
                    else
                      Row(
                        children: [
                          Text(
                            vTexts.temperatureValue(vUnits.temp(vCurrent.temp)),
                            style: vTheme.headlineMedium?.copyWith(color: vColors.temperature),
                          ),
                          const SizedBox(width: 20),
                          Text(
                            vTexts.humidityValue(vNumber.format(vCurrent.humidity)),
                            style: vTheme.headlineMedium?.copyWith(color: vColors.humidity),
                          ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    Text(vTexts.liveKeptNote, style: vTheme.bodySmall),
                    if (widget.background != null && widget.files != null)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(vTexts.backgroundSwitch),
                        subtitle: Text(vTexts.backgroundHelp),
                        value: _followedInBackground.any((pDevice) => pDevice.id == vFollowed.id),
                        onChanged: (pOn) => _setBackground(vFollowed, pOn: pOn),
                      ),
                    if (isTp357sName(vFollowed.name))
                      HistoryFetchSection(
                        link: widget.link,
                        device: vFollowed,
                        controller: widget.controller,
                        files: widget.files,
                      ),
                    if (isTp357Name(vFollowed.name))
                      TextButton(
                        onPressed: () => Navigator.push<void>(
                          pContext,
                          MaterialPageRoute(
                            builder: (_) => DiagnosticScreen(
                              link: widget.link,
                              device: vFollowed,
                              detail: widget.detail,
                              files: widget.files,
                              controller: widget.controller,
                            ),
                          ),
                        ),
                        child: ActionLabel(Icons.open_in_new, vTexts.diagnosticOpen),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          if (_devices.isEmpty && !_failed)
            Text(vTexts.liveSearching)
          else if (_devices.isEmpty)
            Text(vTexts.liveNone),
          if (_devices.isNotEmpty)
            HistoryFetchAllSection(
              link: widget.link,
              devices: _devices,
              controller: widget.controller,
              files: widget.files,
            ),
          for (final vDevice in _devices)
            ListTile(
              title: Text(vDevice.name),
              trailing: vDevice.id == vFollowed?.id
                  ? const Icon(Icons.bluetooth_connected)
                  : TextButton(
                      onPressed: () => _follow(vDevice),
                      child: ActionLabel(Icons.play_arrow, vTexts.liveFollow),
                    ),
            ),
        ],
      ),
    );
  }
}
