/// Lien vers une pièce : le raccourci épinglé sur l'écran d'accueil d'Android ouvre
/// `home:///piece/<nom>`, et la demande d'épinglage passe par `home-pin:///<nom>`. Les noms de
/// pièce sont encodés (espaces, accents, `?` et `#`).
library;

/// Demande d'ouverture d'une pièce. Chaque demande est un objet neuf : la même pièce demandée deux
/// fois s'ouvre deux fois.
class RoomRequest {
  RoomRequest(this.room);

  final String room;
}

/// Lien qu'ouvre le raccourci d'une pièce.
String roomLink(String pRoom) => 'home:///piece/${Uri.encodeComponent(pRoom)}';

/// Lien de la demande d'épinglage d'une pièce, reçu par l'activité native.
String pinLink(String pRoom) => 'home-pin:///${Uri.encodeComponent(pRoom)}';

/// Pièce visée par un lien ou une route d'ouverture ; null quand ce n'est pas un lien de pièce.
/// Lit aussi bien l'adresse complète que la seule route (`/piece/Salon`) que donne Flutter.
String? roomFromLink(String? pLink) {
  if (pLink == null) {
    return null;
  }
  const vMarker = '/piece/';
  final vAt = pLink.indexOf(vMarker);
  if (vAt < 0) {
    return null;
  }
  var vRest = pLink.substring(vAt + vMarker.length);
  final vCut = vRest.indexOf(RegExp(r'[?#]'));
  if (vCut >= 0) {
    vRest = vRest.substring(0, vCut);
  }
  if (vRest.endsWith('/')) {
    vRest = vRest.substring(0, vRest.length - 1);
  }
  try {
    final vRoom = Uri.decodeComponent(vRest);

    return vRoom.trim().isEmpty ? null : vRoom;
  } on ArgumentError {
    return null;
  }
}
