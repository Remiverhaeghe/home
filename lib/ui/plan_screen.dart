import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../background/notify/alert_notifier.dart';
import '../l10n/gen/app_localizations.dart';
import '../logic/absence_check.dart';
import '../logic/ac_units.dart';
import '../logic/alerts.dart';
import '../logic/comfort.dart';
import '../logic/insights.dart';
import '../logic/heating_start.dart';
import '../logic/host_mask.dart';
import '../logic/last_decision.dart';
import '../logic/manual_hold.dart';
import '../logic/plan.dart';
import '../logic/units.dart';
import '../logic/vacation.dart';
import '../state/ac_controller.dart';
import '../state/house_controller.dart';
import '../state/pellet_controller.dart';
import '../state/onecta_controller.dart';
import '../state/plan_controller.dart';
import '../state/relay_controller.dart';
import '../state/sensors_controller.dart';
import '../storage/background_files.dart';
import '../storage/clim_timer_store.dart';
import '../storage/jalon_meters_store.dart';
import '../storage/season_store.dart';
import 'absence_confirm_dialog.dart';
import 'action_label.dart';
import 'alert_levels_section.dart';
import 'boost_dialog.dart';
import 'clim_status_section.dart';
import 'clim_timers_screen.dart';
import 'dashboard_title.dart';
import 'goals_section.dart';
import 'heating_diagnostic_screen.dart';
import 'heating_report_screen.dart';
import 'help_button.dart';
import 'history_schedule_section.dart';
import 'plan_humidity_section.dart';
import 'plan_reports_section.dart';
import 'plan_room_card.dart';
import 'plan_scenarios_section.dart';
import 'plan_stove_cold_section.dart';
import 'plan_summary_section.dart';
import 'quiet_hours_section.dart';
import 'rules_screen.dart';
import 'schedule_screen.dart';
import 'units_scope.dart';

/// Choix des jours d'absence : premier et dernier jour, null si l'utilisateur renonce.
typedef DateRangePicker = Future<DateTimeRange?> Function(BuildContext pContext);

Future<DateTimeRange?> pickAbsence(BuildContext pContext) {
  final vToday = DateUtils.dateOnly(DateTime.now());

  return showDateRangePicker(
    context: pContext,
    firstDate: vToday,
    lastDate: vToday.add(const Duration(days: 365)),
  );
}

const _minTarget = 10.0;
const _maxTarget = 30.0;

/// Températures souhaitées de chaque pièce, mode vacances et alertes en cours.
class PlanScreen extends StatelessWidget {
  const PlanScreen({
    super.key,
    required this.plan,
    required this.ac,
    required this.sensors,
    this.pickRange = pickAbsence,
    this.pickDay = pickReturnDay,
    this.clock = DateTime.now,
    this.pellet,
    this.files,
    this.relays,
    this.house,
    this.notifier,
    this.saveFile,
    this.cloudUnits = const [],
    this.climTimers,
    this.onecta,
  });

  /// Cloud Onecta : requêtes du jour et historique des réglages manuels.
  final OnectaController? onecta;

  /// Programmations horaires des clims ; sans lui, pas de bouton de programmation.
  final ClimTimerStore? climTimers;

  /// Clims du compte Daikin, proposées aussi dans les règles de seuil (température seulement).
  final List<AcUnit> cloudUnits;

  /// Poêle, pour le bilan du chauffage.
  final PelletController? pellet;

  /// Fichiers partagés avec le service d'arrière-plan ; sans eux, pas de résumé du matin.
  final BackgroundFiles? files;

  /// Velux, pour le scénario Aération.
  final RelayController? relays;

  /// Pièces, pour les lectures croisées du bilan chauffage.
  final HouseController? house;

  /// Notifications, pour l'essai depuis le réglage des niveaux d'alerte.
  final AlertNotifier? notifier;

  /// Enregistrement d'un fichier, pour l'export CSV de l'historique des alertes.
  final Future<bool> Function(String pFileName, Uint8List pBytes)? saveFile;
  final PlanController plan;
  final AcController ac;
  final SensorsController sensors;
  final DateRangePicker pickRange;
  final ReturnDayPicker pickDay;
  final DateTime Function() clock;

  String _profileName(AppLocalizations pTexts, ProfileKind pProfile) => switch (pProfile) {
    ProfileKind.comfort => pTexts.planProfileComfort,
    ProfileKind.night => pTexts.planProfileNight,
    ProfileKind.eco => pTexts.planProfileEco,
    ProfileKind.away => pTexts.planProfileAway,
  };

  RoomTargets _withTarget(RoomTargets pTargets, ProfileKind pProfile, double pValue) {
    final vValue = pValue.clamp(_minTarget, _maxTarget).toDouble();

    return RoomTargets(
      comfort: pProfile == ProfileKind.comfort ? vValue : pTargets.comfort,
      night: pProfile == ProfileKind.night ? vValue : pTargets.night,
      eco: pProfile == ProfileKind.eco ? vValue : pTargets.eco,
      away: pProfile == ProfileKind.away ? vValue : pTargets.away,
    );
  }

  Future<void> _change(AcUnit pUnit, ProfileKind pProfile, double pDelta) {
    final vRoom = plan.roomOf(pUnit.host);
    final vTargets = vRoom?.targets ?? const RoomTargets();

    return plan.setRoom(
      Room(
        acHost: pUnit.host,
        targets: _withTarget(vTargets, pProfile, vTargets.of(pProfile) + pDelta),
        schedule: vRoom?.schedule ?? defaultSchedule,
      ),
    );
  }

  Future<void> _setAbsence(BuildContext pContext) async {
    final vRange = await pickRange(pContext);
    if (vRange == null) {
      return;
    }
    // Le dernier jour d'absence est compris : le retour est le lendemain à minuit
    final vReturn = DateUtils.dateOnly(vRange.end).add(const Duration(days: 1));
    final vVacation = VacationMode(from: DateUtils.dateOnly(vRange.start), until: vReturn);
    final vWarnings = absenceWarnings(vVacation, clock(), pStoveOn: plan.stoveRunning);
    if (vWarnings.isNotEmpty) {
      if (!pContext.mounted || !await confirmAbsence(pContext, vWarnings)) {
        return;
      }
    }
    await plan.setVacation(vVacation);
  }

  String _alertText(
    AppLocalizations pTexts,
    SensorAlert pAlert,
    Units pUnits,
    NumberFormat pNumber,
  ) {
    final vValue = pAlert.value ?? 0;

    return switch (pAlert.kind) {
      AlertKind.frost => pTexts.planAlertFrost(pAlert.sensorName, pUnits.temp(vValue)),
      AlertKind.humidity => pTexts.planAlertHumidity(pAlert.sensorName, pNumber.format(vValue)),
      AlertKind.silent => pTexts.planAlertSilent(pAlert.sensorName),
      AlertKind.stuck => pTexts.planAlertStuck(pAlert.sensorName),
      AlertKind.ventilate => pTexts.planAlertVentilate(pAlert.sensorName),
      AlertKind.maintenance => pTexts.planAlertMaintenance(pAlert.sensorName),
      AlertKind.airing => pTexts.planAlertAiring,
      AlertKind.window => pTexts.planAlertWindow(pAlert.sensorName),
      AlertKind.stoveNoEffect => pTexts.planAlertStoveNoEffect(pAlert.sensorName),
      AlertKind.acNoEffect => pTexts.planAlertAcNoEffect(pAlert.sensorName),
      AlertKind.acUnreachable => pTexts.planAlertAcUnreachable(pAlert.sensorName),
      AlertKind.windowLeftOpen => pTexts.planAlertWindowLeftOpen(pAlert.sensorName),
      AlertKind.stockLow => pTexts.planAlertStockLow,
      AlertKind.drift => pTexts.planAlertDrift(pAlert.sensorName),
      AlertKind.mold => pTexts.planAlertMold(pAlert.sensorName),
      AlertKind.relayPhoneSilent => pTexts.planAlertRelaySilent(vValue.round()),
      AlertKind.relayOpenAway => pTexts.planAlertRelayOpenAway(pAlert.sensorName),
    };
  }

  /// Ouvre le choix du coup de chaud, l'enregistre puis applique le plan tout de suite.
  Future<void> _boost(BuildContext pContext, AcUnit pUnit) async {
    final vChoice = await showBoostDialog(
      pContext,
      room: pUnit.name,
      active: plan.boostOf(pUnit.host, clock()),
    );
    if (vChoice == null) {
      return;
    }
    final vKind = vChoice.kind;
    if (vKind == null) {
      await plan.stopBoost(pUnit.host);
    } else {
      await plan.startBoost(pUnit.host, vKind, vChoice.temp, vChoice.minutes, clock());
    }
    await ac.refresh();
    await plan.tick(clock());
  }

  /// Dernière commande du plan sur la clim : heure, réglage et raison, lues dans l'historique.
  String? _decisionLine(BuildContext pContext, AcUnit pUnit) {
    final vHistory = [...?ac.commands?.history, ...?onecta?.commands?.history];
    final vLast = lastPlanDecision(vHistory, {pUnit.name, maskHost(pUnit.host)});
    if (vLast == null) {
      return null;
    }

    return AppLocalizations.of(
      pContext,
    ).roomLastDecision(UnitsScope.of(pContext).time(vLast.at), vLast.text);
  }

  /// Départ du chauffage avant la prochaine plage de confort, d'après la chauffe mesurée.
  String? _heatingLine(BuildContext pContext, AcUnit pUnit) {
    final vRoom = plan.roomOf(pUnit.host);
    final vSensor = sensors.sensors.where((pSensor) => pSensor.name == pUnit.sensorName);
    if (vRoom == null || vSensor.isEmpty) {
      return null;
    }
    final vStart = heatingStart(
      pRoom: vRoom,
      pTime: heatingTime(vSensor.first.readings),
      pNow: clock(),
      pCalendar: plan.calendar,
      pCurrentTemp: vSensor.first.last?.temp,
    );
    if (vStart == null) {
      return null;
    }
    final vUnits = UnitsScope.of(pContext);

    return AppLocalizations.of(
      pContext,
    ).roomHeatingLine(vUnits.time(vStart.startAt), vUnits.time(vStart.slotAt));
  }

  @override
  Widget build(BuildContext pContext) {
    final vTexts = AppLocalizations.of(pContext);
    final vLocale = Localizations.localeOf(pContext).toString();
    final vNumber = NumberFormat('0.0', vLocale);
    final vUnits = UnitsScope.of(pContext);

    return Scaffold(
      appBar: AppBar(
        title: Text(vTexts.planTitle),
        actions: const [HelpButton(topic: HelpTopic.plan)],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([plan, ac, sensors]),
        builder: (pContext, _) {
          final vVacation = plan.vacation;
          final vAlerts = evaluateAlerts(
            sensors.sensors,
            clock(),
            pWatched: plan.watched,
            pHumidityLevel: plan.humidityAlertAt,
            pOutdoor: plan.outdoor,
            pLimits: plan.limits,
            pRooms: plan.sensorRoomOf,
          );
          final vDate = DateFormat.yMMMd(vLocale);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ClimStatusSection(onecta: onecta, timers: climTimers, clock: clock),
              ScenariosSection(
                plan: plan,
                clock: clock,
                pellet: pellet,
                pickDay: pickDay,
                relays: relays,
                files: files,
                rooms: {for (final vUnit in ac.reportUnits) vUnit.host: vUnit.name},
                sensors: sensors.sensors,
              ),
              if (ac.reportUnits.isNotEmpty) ...[
                const SizedBox(height: 16),
                GoalsSection(
                  plan: plan,
                  rooms: {for (final vUnit in ac.reportUnits) vUnit.host: vUnit.name},
                  clock: clock,
                ),
              ],
              const SizedBox(height: 24),
              if (ac.reportUnits.isEmpty)
                Text(vTexts.planNoUnits)
              else ...[
                for (final vUnit in ac.reportUnits)
                  RoomCard(
                    unit: vUnit,
                    targets: plan.roomOf(vUnit.host)?.targets ?? const RoomTargets(),
                    texts: vTexts,
                    units: vUnits,
                    profileName: (pProfile) => _profileName(vTexts, pProfile),
                    onChange: (pProfile, pDelta) => _change(vUnit, pProfile, pDelta),
                    boostUntil: plan.boostOf(vUnit.host, clock())?.until,
                    onBoost: () => _boost(pContext, vUnit),
                    heldUntil: manualHoldUntil(
                      onecta?.commands?.history ?? const [],
                      vUnit.name,
                      clock(),
                    ),
                    lastDecision: _decisionLine(pContext, vUnit),
                    heatingLine: _heatingLine(pContext, vUnit),
                    inPlan: plan.roomOf(vUnit.host) != null,
                    scheduleEmpty:
                        (plan.roomOf(vUnit.host)?.schedule ?? const []).isEmpty &&
                        plan.roomOf(vUnit.host) != null,
                    onRestoreSchedule: () => plan.setSchedule(vUnit.host, defaultSchedule),
                    onTimers: climTimers == null
                        ? null
                        : () => Navigator.push<void>(
                            pContext,
                            MaterialPageRoute(
                              builder: (_) => ClimTimersScreen(store: climTimers!, unit: vUnit),
                            ),
                          ),
                    onSchedule: () => Navigator.push<void>(
                      pContext,
                      MaterialPageRoute(
                        builder: (_) => ScheduleScreen(
                          plan: plan,
                          unit: vUnit,
                          others: [
                            for (final vOther in ac.reportUnits)
                              if (vOther.host != vUnit.host) vOther,
                          ],
                          clock: clock,
                        ),
                      ),
                    ),
                  ),
                Text(vTexts.planScheduleNote, style: Theme.of(pContext).textTheme.bodySmall),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.push<void>(
                    pContext,
                    MaterialPageRoute(
                      builder: (_) => RulesScreen(
                        plan: plan,
                        ac: ac,
                        sensorNames: [for (final vSensor in sensors.sensors) vSensor.name],
                        cloudUnits: cloudUnits,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.rule),
                  label: Text(vTexts.rulesOpen),
                ),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.bar_chart),
                label: Text(vTexts.heatingOpen),
                onPressed: () => Navigator.push<void>(
                  pContext,
                  MaterialPageRoute(
                    builder: (_) => HeatingReportScreen(
                      ac: ac,
                      pellet: pellet,
                      sensors: sensors,
                      house: house,
                      plan: plan,
                      seasons: files == null ? null : FileSeasonStore(files!.folder),
                      meters: files == null ? null : FileJalonMetersStore(files!.folder),
                      saveFile: saveFile,
                      clock: clock,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              StoveColdSection(plan: plan),
              const SizedBox(height: 16),
              HumiditySection(plan: plan),
              const SizedBox(height: 24),
              DashboardTitle(icon: Icons.beach_access, text: vTexts.planVacationTitle),
              const SizedBox(height: 8),
              if (vVacation == null) ...[
                Text(vTexts.planVacationNone),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: () => _setAbsence(pContext),
                    icon: const Icon(Icons.luggage),
                    label: Text(vTexts.planVacationSet),
                  ),
                ),
              ] else ...[
                Text(
                  vTexts.planVacationActive(
                    vDate.format(vVacation.from),
                    vDate.format(vVacation.until.subtract(const Duration(days: 1))),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    onPressed: () => plan.setVacation(null),
                    child: ActionLabel(Icons.stop, vTexts.planVacationStop),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              DashboardTitle(icon: Icons.notifications_outlined, text: vTexts.planAlertsTitle),
              const SizedBox(height: 8),
              if (vAlerts.isEmpty)
                Text(vTexts.planAlertsNone)
              else
                for (final vAlert in vAlerts)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(switch (alertLevel(vAlert.kind)) {
                      AlertLevel.critical => Icons.ac_unit,
                      AlertLevel.important => Icons.warning_amber,
                      AlertLevel.info => Icons.info_outline,
                    }),
                    title: Text(_alertText(vTexts, vAlert, vUnits, vNumber)),
                  ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('diagnostic-open'),
                  onPressed: () => Navigator.push<void>(
                    pContext,
                    MaterialPageRoute(
                      builder: (_) => HeatingDiagnosticScreen(
                        sensors: sensors,
                        ac: ac,
                        pellet: pellet,
                        house: house,
                        watched: plan.watched,
                        clock: clock,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.health_and_safety_outlined),
                  label: Text(vTexts.diagOpen),
                ),
              ),
              if (files != null) ...[
                const SizedBox(height: 24),
                SummarySection(files: files!),
                ReportsSection(files: files!),
                HistoryScheduleSection(files: files!),
                const SizedBox(height: 24),
                QuietHoursSection(files: files!, saveFile: saveFile),
                const SizedBox(height: 24),
                AlertLevelsSection(files: files!, notifier: notifier),
              ],
            ],
          );
        },
      ),
    );
  }
}
