/// La teinte de l'accueil : ce que la maison inspire d'un coup d'œil, tirée du bandeau d'état.
library;

import 'home_status.dart';

enum HomeTone { alert, cold, comfort, warm, unknown }

/// En dessous de cette moyenne des pièces, la maison est fraîche ; à partir de [homeWarmFrom], chaude.
const homeColdBelow = 18.5;
const homeWarmFrom = 23.0;

/// Une alerte en cours l'emporte ; sinon la moyenne des pièces décide ; sans relevé, rien.
HomeTone homeTone(HomeStatus pStatus) {
  if (pStatus.alerts > 0) {
    return HomeTone.alert;
  }
  final vMean = pStatus.mean;
  if (vMean == null) {
    return HomeTone.unknown;
  }

  return vMean < homeColdBelow
      ? HomeTone.cold
      : vMean >= homeWarmFrom
      ? HomeTone.warm
      : HomeTone.comfort;
}
