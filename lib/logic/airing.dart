import 'dart:convert';

/// Durée d'une aération avant le rappel de refermer ou de renvoyer l'impulsion du Velux, quand
/// rien n'est choisi. Les boîtiers de la maison sont des boutons sans retour d'état : Home ne sait
/// pas si la fenêtre est ouverte, il rappelle seulement le temps écoulé.
const defaultAiringMinutes = 15;

/// Durées proposées, en minutes.
const airingChoices = [10, 15, 20, 30, 45, 60];

/// Réglages du scénario Aération : la durée avant le rappel et les Velux à ouvrir, désignés par le
/// nom de leur bouton. Sans choix de Velux ([velux] nul), tous les Velux s'ouvrent.
class AiringSettings {
  const AiringSettings({this.minutes = defaultAiringMinutes, this.velux});

  final int minutes;
  final Set<String>? velux;

  /// Ce bouton doit-il recevoir l'impulsion ?
  bool opens(String pButtonName) => velux == null || velux!.contains(pButtonName);

  String toJson() => jsonEncode({'minutes': minutes, if (velux != null) 'velux': velux!.toList()});
}

/// Relit les réglages ; une valeur hors des choix proposés revient à la valeur de départ.
AiringSettings parseAiringSettings(String pText) {
  try {
    final vJson = jsonDecode(pText) as Map<String, dynamic>;
    final vMinutes = vJson['minutes'];
    final vVelux = vJson['velux'];

    return AiringSettings(
      minutes: vMinutes is int && airingChoices.contains(vMinutes)
          ? vMinutes
          : defaultAiringMinutes,
      velux: vVelux is List ? {for (final vName in vVelux) '$vName'} : null,
    );
  } on Object {
    return const AiringSettings();
  }
}
