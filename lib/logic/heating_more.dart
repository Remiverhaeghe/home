/// Lectures du chauffage qui vont plus loin que le bilan : coût d'un degré, deux saisons côte à
/// côte, montée en température qui ralentit, nuits, ouvertures de fenêtre, chaleur du poêle,
/// seuil de rendement d'une clim, objectif de saison et export. Rien n'est inventé : sans la donnée
/// de l'utilisateur ou assez de relevés, le résultat est null.
library;

import 'dart:convert';

import 'energy_insights.dart';
import 'heating_costs.dart';
import 'insights.dart';
import 'pellet_runs.dart';
import 'plan.dart' show windowDrop, windowSpan;
import 'reading.dart';

/// Coût mensuel en plus (ou économie en moins) quand la consigne bouge de [pDegrees], d'après la
/// part de 7 % par degré déjà utilisée dans le bilan. Un repère, pas une mesure.
double setpointStepCost(double pMonthCost, {double pDegrees = 1}) =>
    pMonthCost * degreeSavingShare * pDegrees;

/// Ce que l'on a gardé d'une saison de chauffe (du 1er octobre au 30 avril).
class SeasonRecord {
  const SeasonRecord({
    required this.days,
    required this.climHours,
    required this.stoveHours,
    this.cost,
  });

  /// Jours couverts par les relevés.
  final int days;
  final double climHours;
  final double stoveHours;
  final double? cost;

  Map<String, dynamic> toJson() => {
    'jours': days,
    'heuresClim': climHours,
    'heuresPoele': stoveHours,
    if (cost != null) 'cout': cost,
  };
}

/// Année du 1er octobre qui ouvre la saison de [pNow], comme clé : « 2026 » pour 2026-2027.
String seasonKey(DateTime pNow) => '${seasonStart(pNow).year}';

/// Saisons gardées, avec la saison en cours remplacée par [pReport] sauf si elle en couvrait déjà
/// plus (les jours gardés par l'appli sont limités : le bilan d'une longue saison ne doit pas
/// maigrir).
Map<String, SeasonRecord> updatedSeasons(
  Map<String, SeasonRecord> pSeasons,
  SeasonReport pReport,
  DateTime pNow,
) {
  final vKey = seasonKey(pNow);
  final vOld = pSeasons[vKey];
  if (vOld != null && vOld.days > pReport.days) {
    return pSeasons;
  }

  return {
    ...pSeasons,
    vKey: SeasonRecord(
      days: pReport.days,
      climHours: pReport.climHours,
      stoveHours: pReport.stoveHours,
      cost: pReport.cost,
    ),
  };
}

/// La saison en cours et la précédente, dans la mesure où elles sont gardées.
typedef SeasonPair = ({SeasonRecord? current, SeasonRecord? previous});

SeasonPair seasonPair(Map<String, SeasonRecord> pSeasons, DateTime pNow) => (
  current: pSeasons[seasonKey(pNow)],
  previous: pSeasons['${seasonStart(pNow).year - 1}'],
);

/// Ce que l'appli garde sur les saisons : l'objectif de dépense et chaque saison.
class SeasonData {
  const SeasonData({this.goal, this.seasons = const {}});

  /// Dépense de la saison visée, en euros ; null sans objectif.
  final double? goal;
  final Map<String, SeasonRecord> seasons;

  SeasonData withGoal(double? pGoal) =>
      SeasonData(goal: pGoal != null && pGoal > 0 ? pGoal : null, seasons: seasons);

  SeasonData withSeasons(Map<String, SeasonRecord> pSeasons) =>
      SeasonData(goal: goal, seasons: pSeasons);
}

String seasonDataJson(SeasonData pData) => jsonEncode({
  if (pData.goal != null) 'objectif': pData.goal,
  'saisons': {for (final vEntry in pData.seasons.entries) vEntry.key: vEntry.value.toJson()},
});

/// Relit `saisons.json` ; un fichier illisible ou une saison incomplète est ignoré.
SeasonData parseSeasonData(String pJson) {
  try {
    final vRoot = jsonDecode(pJson);
    if (vRoot is! Map<String, dynamic>) {
      return const SeasonData();
    }
    final vGoal = vRoot['objectif'];
    final vSeasons = <String, SeasonRecord>{};
    final vRaw = vRoot['saisons'];
    if (vRaw is Map<String, dynamic>) {
      for (final vEntry in vRaw.entries) {
        final vValue = vEntry.value;
        if (vValue is! Map<String, dynamic>) {
          continue;
        }
        final vDays = vValue['jours'];
        final vClim = vValue['heuresClim'];
        final vStove = vValue['heuresPoele'];
        final vCost = vValue['cout'];
        if (vDays is int && vClim is num && vStove is num) {
          vSeasons[vEntry.key] = SeasonRecord(
            days: vDays,
            climHours: vClim.toDouble(),
            stoveHours: vStove.toDouble(),
            cost: vCost is num ? vCost.toDouble() : null,
          );
        }
      }
    }

    return SeasonData(goal: vGoal is num && vGoal > 0 ? vGoal.toDouble() : null, seasons: vSeasons);
  } on FormatException {
    return const SeasonData();
  }
}

/// Nombre de montées mesurées, de chaque côté, pour oser parler d'une dérive.
const driftMinRises = 3;

/// Rapport de durée à partir duquel la montée en température est dite plus lente qu'avant.
const driftSlowRatio = 1.25;

/// Rapport entre le temps de chauffe des [pDays] derniers jours et celui des [pDays] d'avant ; plus
/// de 1 : la pièce chauffe plus lentement. Null sans assez de montées des deux côtés.
double? heatingSlowdown(List<Reading> pReadings, DateTime pNow, {int pDays = 30}) {
  final vStart = pNow.subtract(Duration(days: pDays));
  final vBefore = pNow.subtract(Duration(days: pDays * 2));
  final vRecent = heatingTime([
    for (final vReading in pReadings)
      if (vReading.at.isAfter(vStart) && !vReading.at.isAfter(pNow)) vReading,
  ]);
  final vPrevious = heatingTime([
    for (final vReading in pReadings)
      if (vReading.at.isAfter(vBefore) && !vReading.at.isAfter(vStart)) vReading,
  ]);
  if (vRecent == null ||
      vPrevious == null ||
      vRecent.count < driftMinRises ||
      vPrevious.count < driftMinRises ||
      vPrevious.median.inSeconds == 0) {
    return null;
  }

  return vRecent.median.inSeconds / vPrevious.median.inSeconds;
}

bool isSlowdownAlert(double pRatio) => pRatio >= driftSlowRatio;

/// Relevés de nuit (23 h à 6 h) minimum pour donner une moyenne.
const nightMinReadings = 20;

/// Température moyenne de la nuit sur les [pDays] derniers jours, null sans assez de relevés.
double? nightMean(List<Reading> pReadings, DateTime pNow, {int pDays = 14}) {
  final vStart = pNow.subtract(Duration(days: pDays));
  var vSum = 0.0;
  var vCount = 0;
  for (final vReading in pReadings) {
    final vHour = vReading.at.hour;
    if (vReading.at.isAfter(vStart) && !vReading.at.isAfter(pNow) && (vHour >= 23 || vHour < 6)) {
      vSum += vReading.temp;
      vCount++;
    }
  }

  return vCount < nightMinReadings ? null : vSum / vCount;
}

/// Après une ouverture repérée, on n'en recompte pas avant ce délai : une même chute n'est qu'une
/// ouverture.
const windowEpisodeGap = Duration(hours: 3);

/// Ouvertures de fenêtre repérées dans les relevés des [pDays] derniers jours : chute d'au moins
/// [windowDrop] °C en [windowSpan], comme le plan. Approximatif : un courant d'air passager compte.
int windowEpisodes(List<Reading> pReadings, DateTime pNow, {int pDays = 30}) {
  final vStart = pNow.subtract(Duration(days: pDays));
  final vInside = [
    for (final vReading in pReadings)
      if (vReading.at.isAfter(vStart) && !vReading.at.isAfter(pNow)) vReading,
  ]..sort((pA, pB) => pA.at.compareTo(pB.at));
  var vCount = 0;
  DateTime? vLastEpisode;
  for (var vIndex = 1; vIndex < vInside.length; vIndex++) {
    final vNow = vInside[vIndex];
    if (vLastEpisode != null && vNow.at.difference(vLastEpisode) < windowEpisodeGap) {
      continue;
    }
    var vHighest = vNow.temp;
    for (var vBack = vIndex - 1; vBack >= 0; vBack--) {
      final vOlder = vInside[vBack];
      if (vNow.at.difference(vOlder.at) > windowSpan) {
        break;
      }
      if (vOlder.temp > vHighest) {
        vHighest = vOlder.temp;
      }
    }
    if (vHighest - vNow.temp >= windowDrop) {
      vCount++;
      vLastEpisode = vNow.at;
    }
  }

  return vCount;
}

/// Chaleur tirée du poêle sur [pDays] jours, en kWh, d'après le débit donné par l'utilisateur et le
/// repère de [pelletKwhPerKg] ; null sans débit ni marche.
double? stoveHeatKwh(PelletRuns pRuns, int pDays, DateTime pNow) {
  final vKg = pRuns.kgFor(pRuns.hoursOver(pDays, pNow));

  return vKg == null || vKg <= 0 ? null : vKg * pelletKwhPerKg;
}

/// Rendement (kWh de chaleur par kWh électrique) à partir duquel la clim chauffe moins cher que le
/// poêle : le prix du kWh électrique divisé par celui du kWh de pellets.
double? breakEvenCop(FuelPrices? pPrices) =>
    pPrices == null || pPrices.pellet <= 0 ? null : pPrices.electric / pPrices.pellet;

/// Jours de la saison de chauffe, du 1er octobre au 30 avril.
int seasonLengthDays(DateTime pNow) {
  final vStart = seasonStart(pNow);

  return DateTime(vStart.year + 1, 4, 30).difference(vStart).inDays + 1;
}

/// Jours de saison écoulés avant lesquels on ne projette rien : trop peu pour que la moyenne dise
/// quelque chose.
const goalMinDays = 14;

/// Où en est l'objectif de la saison : dépense à ce jour et au rythme actuel jusqu'à la fin.
class GoalProgress {
  const GoalProgress({required this.spent, required this.goal, this.projected});

  final double spent;
  final double goal;

  /// Dépense en fin de saison au rythme actuel, null en début de saison.
  final double? projected;

  bool get exceeded => spent > goal;
  bool get projectedOver => (projected ?? 0) > goal;
}

GoalProgress goalProgress({
  required double pSpent,
  required double pGoal,
  required int pDaysDone,
  required int pSeasonDays,
}) => GoalProgress(
  spent: pSpent,
  goal: pGoal,
  projected: pDaysDone < goalMinDays ? null : pSpent / pDaysDone * pSeasonDays,
);

String _hours(double pValue) => pValue.toStringAsFixed(1).replaceAll('.', ',');

/// Heures de marche par jour et par appareil, en CSV pour un tableur (séparateur « ; », virgule
/// décimale) : une ligne par jour et par appareil, du plus ancien au plus récent.
String heatingCsv(Map<String, Map<String, int>> pMinutesByDevice) {
  final vRows = <(String, String, double)>[];
  for (final vDevice in pMinutesByDevice.entries) {
    for (final vDay in vDevice.value.entries) {
      vRows.add((vDay.key, vDevice.key, vDay.value / 60));
    }
  }
  vRows.sort((pA, pB) {
    final vByDay = pA.$1.compareTo(pB.$1);

    return vByDay != 0 ? vByDay : pA.$2.compareTo(pB.$2);
  });
  final vBuffer = StringBuffer('date;appareil;heures_de_marche\n');
  for (final vRow in vRows) {
    vBuffer.writeln('${vRow.$1};${vRow.$2};${_hours(vRow.$3)}');
  }

  return vBuffer.toString();
}
