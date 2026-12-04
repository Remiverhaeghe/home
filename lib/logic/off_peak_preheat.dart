/// Avance du chauffage pour finir dans les heures creuses du contrat (la plage réglée avec le coût
/// du chauffage).
library;

import 'heating_costs.dart';

/// Écart au-delà duquel on ne chauffe pas plus tôt pour profiter des heures creuses : la pièce
/// perdrait en attendant plus que le tarif ne fait gagner.
const offPeakMaxEarly = Duration(hours: 1);

extension OffPeakPreheat on OffPeak {
  /// Dernière fin de plage qui n'est pas après [pAt].
  DateTime lastEndAtOrBefore(DateTime pAt) {
    var vEnd = DateTime(pAt.year, pAt.month, pAt.day, endHour);
    if (vEnd.isAfter(pAt)) {
      vEnd = DateTime(pAt.year, pAt.month, pAt.day - 1, endHour);
    }

    return vEnd;
  }

  /// Heure où lancer le chauffage. Si la plage se termine au plus [offPeakMaxEarly] avant
  /// [pStartAt], on chauffe pendant les [pLead] qui précèdent cette fin : la pièce est chaude à la
  /// fin de la plage, au tarif réduit. Sinon [pStartAt] ne change pas.
  DateTime preheatStart(DateTime pStartAt, Duration pLead) {
    final vEnd = lastEndAtOrBefore(pStartAt);
    final vEarly = pStartAt.difference(vEnd);
    if (vEarly > Duration.zero && vEarly <= offPeakMaxEarly) {
      return vEnd.subtract(pLead);
    }

    return pStartAt;
  }
}
