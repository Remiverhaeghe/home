/// Compteur d'électricité de Jalon (fichier `jalon-compteurs`) : les relevés d'index servent à dire
/// ce que la maison a vraiment consommé un mois, à côté de l'estimation des clims.
library;

import 'dart:convert';

/// Un relevé d'index : le jour et la valeur du compteur, en kWh.
class MeterPoint {
  const MeterPoint({required this.date, required this.value});

  final DateTime date;
  final double value;

  Map<String, Object?> toJson() => {'date': _dayText(date), 'value': value};
}

String _dayText(DateTime pDate) =>
    '${pDate.year.toString().padLeft(4, '0')}-${pDate.month.toString().padLeft(2, '0')}-'
    '${pDate.day.toString().padLeft(2, '0')}';

/// Relevés d'un compteur d'électricité d'un fichier de Jalon. Quand le fichier en compte
/// plusieurs, le mieux relevé est gardé. Null quand le texte n'est pas un export de compteurs de
/// Jalon ; liste vide quand il n'a aucun compteur d'électricité.
List<MeterPoint>? parseJalonElectricity(String pText) {
  final Object? vDecoded;
  try {
    vDecoded = jsonDecode(pText);
  } on FormatException {
    return null;
  }
  if (vDecoded is! Map<String, Object?> ||
      vDecoded['app'] != 'jalon' ||
      vDecoded['kind'] != 'compteurs' ||
      vDecoded['meters'] is! List<Object?>) {
    return null;
  }
  var rBest = <MeterPoint>[];
  for (final vMeter in vDecoded['meters']! as List<Object?>) {
    if (vMeter is! Map<String, Object?> || vMeter['kind'] != 'electricity') {
      continue;
    }
    final vPoints = _points(vMeter['readings']);
    if (vPoints.length > rBest.length) {
      rBest = vPoints;
    }
  }

  return rBest;
}

List<MeterPoint> _points(Object? pRaw) {
  if (pRaw is! List<Object?>) {
    return const [];
  }
  final rPoints = <MeterPoint>[];
  for (final vItem in pRaw) {
    if (vItem is! Map<String, Object?>) {
      continue;
    }
    final vDate = vItem['date'] is String ? DateTime.tryParse(vItem['date']! as String) : null;
    final vValue = vItem['value'];
    if (vDate != null && vValue is num && vValue >= 0) {
      rPoints.add(MeterPoint(date: vDate, value: vValue.toDouble()));
    }
  }
  rPoints.sort((pA, pB) => pA.date.compareTo(pB.date));

  return rPoints;
}

/// Relevés gardés sur le téléphone, écrits et relus.
String meterPointsJson(List<MeterPoint> pPoints) => jsonEncode({
  'version': 1,
  'points': [for (final vPoint in pPoints) vPoint.toJson()],
});

List<MeterPoint> parseMeterPoints(String pText) {
  try {
    final vDecoded = jsonDecode(pText);

    return vDecoded is Map<String, Object?> ? _points(vDecoded['points']) : const [];
  } on FormatException {
    return const [];
  }
}

/// Consommation du mois [pMonth] de l'année [pYear], en kWh : chaque période entre deux relevés est
/// répartie au prorata de ses jours. Null quand les relevés ne couvrent pas tout le mois (un mois
/// à moitié couvert donnerait un chiffre trompeur) ou quand l'index a baissé dans le mois
/// (compteur changé, relevé mal saisi).
double? kwhOfMonth(List<MeterPoint> pPoints, int pYear, int pMonth) {
  final vStart = DateTime.utc(pYear, pMonth);
  final vEnd = DateTime.utc(pYear, pMonth + 1);
  if (pPoints.length < 2) {
    return null;
  }
  DateTime day(DateTime pDate) => DateTime.utc(pDate.year, pDate.month, pDate.day);
  if (day(pPoints.first.date).isAfter(vStart) || day(pPoints.last.date).isBefore(vEnd)) {
    return null;
  }
  var rTotal = 0.0;
  for (var vIndex = 1; vIndex < pPoints.length; vIndex++) {
    final vFrom = day(pPoints[vIndex - 1].date);
    final vTo = day(pPoints[vIndex].date);
    final vDays = vTo.difference(vFrom).inDays;
    if (vDays <= 0) {
      continue;
    }
    final vUsed = pPoints[vIndex].value - pPoints[vIndex - 1].value;
    final vFirst = vFrom.isAfter(vStart) ? vFrom : vStart;
    final vLast = vTo.isBefore(vEnd) ? vTo : vEnd;
    final vInside = vLast.difference(vFirst).inDays;
    if (vInside <= 0) {
      continue;
    }
    if (vUsed < 0) {
      return null;
    }
    rTotal += vUsed / vDays * vInside;
  }

  return rTotal;
}
