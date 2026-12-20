import 'dart:io';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../../logic/alert_texts.dart';
import '../../logic/alerts.dart' show AlertKind;
import '../../logic/native_action.dart';
import '../../storage/native_inbox.dart';

/// Identifiants des boutons de la notification du service.
const awayButtonId = 'absent';
const backButtonId = 'retour';
const acOffButtonId = 'clim_off';
const airingButtonId = 'aerer';

/// Boutons de la notification du service : partir sans ouvrir l'appli, ou annuler l'absence. Le
/// texte d'une notification n'a pas de contexte de traduction, comme ceux du service.
const serviceButtons = [
  NotificationButton(id: awayButtonId, text: 'Absent'),
  NotificationButton(id: backButtonId, text: 'Retour'),
];

/// Action demandée par un bouton, null pour un identifiant inconnu.
NativeAction? actionOfButton(String pId) => switch (pId) {
  awayButtonId => NativeAction.away,
  backButtonId => NativeAction.back,
  acOffButtonId => NativeAction.acOff,
  airingButtonId => NativeAction.airing,
  _ => null,
};

/// Boutons ajoutés à la notification d'une alerte : éteindre les clims quand elles chauffent pour
/// rien, rappel d'aération quand l'air est trop humide. Aucun pour les autres alertes.
List<({String id, String text})> alertButtons(
  AlertKind pKind, {
  AlertTexts pTexts = const FrenchAlertTexts(),
}) => switch (pKind) {
  AlertKind.windowLeftOpen ||
  AlertKind.window ||
  AlertKind.acNoEffect => [(id: acOffButtonId, text: pTexts.acOffButton)],
  AlertKind.ventilate || AlertKind.humidity => [(id: airingButtonId, text: pTexts.airingButton)],
  _ => const [],
};

/// Note la demande d'un bouton dans la boîte aux lettres ; le plan la prend au tour qui suit.
/// Renvoie false pour un bouton inconnu.
Future<bool> postButtonAction(Directory pFolder, String pId, DateTime pNow) async {
  final vAction = actionOfButton(pId);
  if (vAction == null) {
    return false;
  }
  await NativeInbox(pFolder).post(vAction, pNow);

  return true;
}
