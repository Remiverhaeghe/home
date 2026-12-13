import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';

import '../logic/alerts.dart';
import 'notification_actions.dart';

/// Réponse à un bouton d'une notification d'alerte : la demande est notée dans la boîte aux lettres,
/// le plan l'applique au tour suivant. Appelée aussi dans un isolat sans l'appli, d'où
/// l'enregistrement des greffons.
@pragma('vm:entry-point')
void alertActionResponse(NotificationResponse pResponse) {
  unawaited(_postAlertAction(pResponse));
}

Future<void> _postAlertAction(NotificationResponse pResponse) async {
  final vId = pResponse.actionId;
  if (vId == null) {
    return;
  }
  DartPluginRegistrant.ensureInitialized();
  await postButtonAction(await getApplicationDocumentsDirectory(), vId, DateTime.now());
}

/// Affiche les alertes sous forme de notifications ; remplacé par un faux dans les tests.
abstract interface class AlertNotifier {
  /// [pLevels] : niveaux choisis par l'utilisateur, qui l'emportent sur ceux de départ.
  Future<void> show(List<SensorAlert> pAlerts, [Map<AlertKind, AlertLevel> pLevels = const {}]);

  /// Résumé du matin : une notification discrète, sans son.
  Future<void> showSummary(String pTitle, String pBody, {int pId = summaryNotificationId});
}

/// Notifications Android avec son et bannière, une par alerte : une alerte qui dure garde la même
/// notification, elle n'en ajoute pas une nouvelle à chaque tour.
class LocalAlertNotifier implements AlertNotifier {
  LocalAlertNotifier() : _plugin = FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  var _ready = false;

  Future<void> _init() async {
    if (_ready) {
      return;
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: alertActionResponse,
      onDidReceiveBackgroundNotificationResponse: alertActionResponse,
    );
    _ready = true;
  }

  /// Demande l'accord d'afficher des notifications (Android 13 et plus).
  Future<void> requestPermission() async {
    await _init();
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  @override
  Future<void> show(
    List<SensorAlert> pAlerts, [
    Map<AlertKind, AlertLevel> pLevels = const {},
  ]) async {
    if (pAlerts.isEmpty) {
      return;
    }
    await _init();
    for (final vAlert in pAlerts) {
      await _plugin.show(
        id: notificationId(vAlert),
        title: alertTitle(vAlert),
        body: alertSummary([vAlert]),
        notificationDetails: NotificationDetails(
          android: withAlertButtons(alertChannel(alertLevel(vAlert.kind, pLevels)), vAlert.kind),
        ),
      );
    }
  }

  @override
  Future<void> showSummary(String pTitle, String pBody, {int pId = summaryNotificationId}) async {
    await _init();
    await _plugin.show(
      id: pId,
      title: pTitle,
      body: pBody,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'resume_maison',
          'Résumé de la maison',
          channelDescription: 'Résumé du matin : pièces fraîches ou humides',
          importance: Importance.low,
          priority: Priority.low,
        ),
      ),
    );
  }
}

/// Le canal d'une alerte avec les boutons de son type ; sans bouton, le canal tel quel.
AndroidNotificationDetails withAlertButtons(AndroidNotificationDetails pChannel, AlertKind pKind) {
  final vButtons = alertButtons(pKind);
  if (vButtons.isEmpty) {
    return pChannel;
  }

  return AndroidNotificationDetails(
    pChannel.channelId,
    pChannel.channelName,
    channelDescription: pChannel.channelDescription,
    importance: pChannel.importance,
    priority: pChannel.priority,
    onlyAlertOnce: pChannel.onlyAlertOnce,
    actions: [
      for (final vButton in vButtons)
        AndroidNotificationAction(vButton.id, vButton.text, cancelNotification: true),
    ],
  );
}

/// Numéro de la notification du résumé : le résumé du lendemain remplace celui de la veille.
const summaryNotificationId = 1;

/// Le bilan du soir et celui de la semaine ont leur notification : ils ne remplacent pas le résumé.
const eveningNotificationId = 2;
const weeklyNotificationId = 3;

/// Relevé interrompu depuis longtemps.
const outageNotificationId = 4;

/// Capteurs isolés muets, pendant que les autres répondent.
const silentSensorNotificationId = 5;

/// Les requêtes du cloud Onecta approchent de la limite du jour.
const quotaNotificationId = 6;

/// Pile d'un capteur annoncée faible.
const lowBatteryNotificationId = 7;

/// Fin de la récupération planifiée de l'historique des capteurs.
const historyNotificationId = 8;

/// Numéro stable d'une alerte : la même alerte remplace sa notification.
int notificationId(SensorAlert pAlert) => pAlert.key.hashCode & 0x7fffffff;

/// Titre court de la notification.
String alertTitle(SensorAlert pAlert) => switch (pAlert.kind) {
  AlertKind.frost => 'Risque de gel',
  AlertKind.humidity => 'Humidité haute',
  AlertKind.silent => 'Capteur muet',
  AlertKind.stuck => 'Capteur figé',
  AlertKind.ventilate => 'Aération conseillée',
  AlertKind.maintenance => 'Entretien à faire',
  AlertKind.airing => 'Aération terminée',
  AlertKind.window => 'Fenêtre ouverte ?',
  AlertKind.stoveNoEffect => 'Poêle sans effet',
  AlertKind.acNoEffect => 'Clim sans effet',
  AlertKind.acUnreachable => 'Clim injoignable',
  AlertKind.windowLeftOpen => 'Fenêtre restée ouverte ?',
  AlertKind.stockLow => 'Pellets bientôt épuisés',
  AlertKind.drift => 'Capteur qui dérive',
  AlertKind.mold => 'Risque de moisissure',
  AlertKind.relayPhoneSilent => 'Téléphone relais muet',
  AlertKind.relayOpenAway => 'Ouvert pendant l\'absence',
};

/// Canal Android de chaque niveau : le critique passe en tête, l'information reste discrète.
AndroidNotificationDetails alertChannel(AlertLevel pLevel) => switch (pLevel) {
  AlertLevel.critical => const AndroidNotificationDetails(
    'alertes_critiques',
    'Alertes critiques',
    channelDescription: 'Risque de gel',
    importance: Importance.max,
    priority: Priority.max,
    onlyAlertOnce: true,
  ),
  AlertLevel.important => const AndroidNotificationDetails(
    'alertes_maison',
    'Alertes de la maison',
    channelDescription: 'Humidité haute, capteur muet ou figé',
    importance: Importance.high,
    priority: Priority.high,
    onlyAlertOnce: true,
  ),
  AlertLevel.info => const AndroidNotificationDetails(
    'alertes_infos',
    'Conseils et entretien',
    channelDescription: 'Aération conseillée, entretien à faire',
    importance: Importance.low,
    priority: Priority.low,
    onlyAlertOnce: true,
  ),
};
