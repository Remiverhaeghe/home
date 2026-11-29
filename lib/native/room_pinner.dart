import 'package:url_launcher/url_launcher.dart';

import '../logic/room_link.dart';

/// Demande à Android d'épingler un raccourci vers [pRoom] sur l'écran d'accueil. L'activité native
/// `PinRoomActivity` reçoit le lien, Android demande confirmation à l'utilisateur. Renvoie false
/// quand la demande n'a pas pu partir. Remplacée par une fausse dans les tests.
Future<bool> pinRoomShortcut(String pRoom) async {
  try {
    return await launchUrl(
      Uri.parse(pinLink(pRoom)),
      mode: LaunchMode.externalNonBrowserApplication,
    );
  } on Object {
    return false;
  }
}
