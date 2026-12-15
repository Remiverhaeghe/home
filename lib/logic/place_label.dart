/// Nom d'un capteur dans sa pièce, pour les alertes : « Salon (TP357 fenêtre) », ou seulement
/// « Salon » quand le capteur porte déjà le nom de sa pièce, pour ne pas lire « Salon (Salon) ».
String placeLabel(String pRoom, String pTitle) {
  final vRoom = pRoom.trim();
  final vTitle = pTitle.trim();
  final rLabel = vTitle.isEmpty || vTitle.toLowerCase() == vRoom.toLowerCase()
      ? vRoom
      : '$vRoom ($vTitle)';

  return rLabel;
}
