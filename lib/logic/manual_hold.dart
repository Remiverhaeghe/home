/// Pause du plan après un geste manuel : si tu règles ou coupes une clim toi-même, le plan la laisse
/// tranquille quelques heures au lieu de la remettre comme il l'entend au tour suivant.
library;

import 'command_history.dart';

const manualHold = Duration(hours: 3);

/// Noms des clims du cloud réglées à la main depuis moins de [manualHold]. L'historique note
/// `clim <nom> : <réglage>` ; seules comptent les commandes manuelles sur les clims.
Set<String> manuallyHeldClims(List<CommandEntry> pHistory, DateTime pNow) {
  final rNames = <String>{};
  for (final vEntry in pHistory) {
    final vAge = pNow.difference(vEntry.at);
    if (vEntry.source != CommandSource.manual ||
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
