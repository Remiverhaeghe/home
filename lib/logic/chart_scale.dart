
/// Fenêtre de la courbe après un pincement : [pBaseFrom] à [pBaseTo] au début du geste, [pScale]
/// le facteur de zoom (plus de 1 : on se rapproche), [pStartFocus] et [pFocus] la place des doigts
/// (0 à 1) au début et maintenant. Le temps sous les doigts reste sous les doigts ; la fenêtre
/// reste dans [pFullFrom] à [pFullTo] et ne descend pas sous [pMinLength].
({DateTime from, DateTime to}) zoomWindow({
  required DateTime pFullFrom,
  required DateTime pFullTo,
  required DateTime pBaseFrom,
  required DateTime pBaseTo,
  required double pScale,
  required double pStartFocus,
  required double pFocus,
  Duration pMinLength = const Duration(minutes: 30),
}) {
  final vFull = pFullTo.difference(pFullFrom).inMilliseconds;
  final vBase = pBaseTo.difference(pBaseFrom).inMilliseconds;
  if (vFull <= 0 || vBase <= 0 || pScale <= 0) {
    return (from: pFullFrom, to: pFullTo);
  }
  final vMin = pMinLength.inMilliseconds < vFull ? pMinLength.inMilliseconds : vFull;
  var vLength = (vBase / pScale).round();
  vLength = vLength < vMin ? vMin : (vLength > vFull ? vFull : vLength);
  final vAnchor = pBaseFrom.millisecondsSinceEpoch + vBase * pStartFocus;
  var vFrom = (vAnchor - vLength * pFocus).round();
  final vFullFrom = pFullFrom.millisecondsSinceEpoch;
  final vFullTo = pFullTo.millisecondsSinceEpoch;
  if (vFrom < vFullFrom) {
    vFrom = vFullFrom;
  }
  if (vFrom + vLength > vFullTo) {
    vFrom = vFullTo - vLength;
  }

  return (
    from: DateTime.fromMillisecondsSinceEpoch(vFrom),
    to: DateTime.fromMillisecondsSinceEpoch(vFrom + vLength),
  );
}
