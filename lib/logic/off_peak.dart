/// Heures creuses du contrat d'électricité : une plage par jour, qui peut passer minuit. Le plan
/// s'en sert pour finir de chauffer dans la plage quand la plage de confort suit de peu.
library;

/// Écart au-delà duquel on ne chauffe pas plus tôt pour profiter des heures creuses : la pièce
/// perdrait en attendant plus que le tarif ne fait gagner.
const offPeakMaxEarly = Duration(hours: 1);

class OffPeak {
  const OffPeak({required this.startMinute, required this.endMinute});

  /// Heures creuses de nuit les plus courantes : 22 h 30 à 6 h 30.
  static const common = OffPeak(startMinute: 22 * 60 + 30, endMinute: 6 * 60 + 30);

  /// Début et fin de la plage, en minutes depuis minuit.
  final int startMinute;
  final int endMinute;

  /// Plage valide : bornes dans la journée et durée non nulle.
  bool get isValid =>
      startMinute >= 0 &&
      startMinute < 1440 &&
      endMinute >= 0 &&
      endMinute < 1440 &&
      startMinute != endMinute;

  /// Vrai quand [pAt] tombe dans les heures creuses.
  bool contains(DateTime pAt) {
    final vMinute = pAt.hour * 60 + pAt.minute;

    return startMinute < endMinute
        ? vMinute >= startMinute && vMinute < endMinute
        : vMinute >= startMinute || vMinute < endMinute;
  }

  /// Dernière fin de plage qui n'est pas après [pAt].
  DateTime lastEndAtOrBefore(DateTime pAt) {
    var vEnd = DateTime(pAt.year, pAt.month, pAt.day, 0, endMinute);
    if (vEnd.isAfter(pAt)) {
      vEnd = DateTime(pAt.year, pAt.month, pAt.day - 1, 0, endMinute);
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

  Map<String, int> toJson() => {'debut': startMinute, 'fin': endMinute};

  static OffPeak? fromJson(Object? pNode) {
    if (pNode is! Map<String, dynamic>) {
      return null;
    }
    final vStart = pNode['debut'];
    final vEnd = pNode['fin'];
    if (vStart is! int || vEnd is! int) {
      return null;
    }
    final vResult = OffPeak(startMinute: vStart, endMinute: vEnd);

    return vResult.isValid ? vResult : null;
  }

  @override
  bool operator ==(Object pOther) =>
      pOther is OffPeak && pOther.startMinute == startMinute && pOther.endMinute == endMinute;

  @override
  int get hashCode => Object.hash(startMinute, endMinute);
}
