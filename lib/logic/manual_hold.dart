/// Pause du plan après un geste manuel : si tu règles ou coupes une clim toi-même, le plan la laisse
/// tranquille quelques heures au lieu de la remettre comme il l'entend au tour suivant.
library;

import 'command_history.dart';

const manualHold = Duration(hours: 3);

/// Noms des clims du cloud réglées à la main depuis moins de [manualHold], ou changées hors de
/// l'appli (télécommande, appli de Daikin). L'historique note `clim <nom> : <réglage>` ; seuls
/// comptent les gestes manuels ou extérieurs sur les clims.
Set<String> manuallyHeldClims(List<CommandEntry> pHistory, DateTime pNow) {
  final rNames = <String>{};
  for (final vEntry in pHistory) {
    final vAge = pNow.difference(vEntry.at);
    if ((vEntry.source != CommandSource.manual && vEntry.source != CommandSource.external) ||
        vEntry.kind != CommandKind.ac ||
        vAge.isNegative ||
        vAge >= manualHold ||
        !vEntry.text.startsWith('clim ')) {
      continue;
    }
    final vEnd = vEntry.text.indexOf(' : ');
    if (vEnd > 5) {
      rNames.add(vEntry.text.substring(5, vEnd));
    }
  }

  return rNames;
}

/// Fin de la pause du plan pour la clim [pName], ou null si elle n'a pas été réglée à la main
/// depuis moins de [manualHold].
DateTime? manualHoldUntil(List<CommandEntry> pHistory, String pName, DateTime pNow) {
  DateTime? rUntil;
  for (final vEntry in pHistory) {
    final vAge = pNow.difference(vEntry.at);
    if (vEntry.source != CommandSource.manual ||
        vEntry.kind != CommandKind.ac ||
        vAge.isNegative ||
        vAge >= manualHold ||
        !vEntry.text.startsWith('clim $pName : ')) {
      continue;
    }
    final vEnd = vEntry.at.add(manualHold);
    if (rUntil == null || vEnd.isAfter(rUntil)) {
      rUntil = vEnd;
    }
  }

  return rUntil;
}

/// Fin de la pause du plan pour une clim réglée hors de l'appli (télécommande, appli du
/// constructeur) : [pLabel] est le début du texte de l'historique (`clim <adresse masquée>`). Null
/// quand aucun changement de ce genre n'a été noté depuis moins de [manualHold].
DateTime? externalHoldUntil(List<CommandEntry> pHistory, String pLabel, DateTime pNow) {
  DateTime? rUntil;
  for (final vEntry in pHistory) {
    final vAge = pNow.difference(vEntry.at);
    if (vEntry.source != CommandSource.external ||
        vAge.isNegative ||
        vAge >= manualHold ||
        !vEntry.text.startsWith('$pLabel : ')) {
      continue;
    }
    final vEnd = vEntry.at.add(manualHold);
    if (rUntil == null || vEnd.isAfter(rUntil)) {
      rUntil = vEnd;
    }
  }

  return rUntil;
}
