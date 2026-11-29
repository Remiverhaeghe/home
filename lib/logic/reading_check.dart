import 'reading.dart';

/// Un thermo-hygromètre ne sort jamais de ces plages : au-delà, la mesure est une erreur de
/// lecture ou d'import.
const checkTempMin = -40.0;
const checkTempMax = 80.0;
const checkHumidityMin = 0.0;
const checkHumidityMax = 100.0;

/// Marge sur l'heure du téléphone avant de dire qu'un relevé vient du futur (horloge d'un capteur
/// un peu en avance, fuseau).
const checkFutureSlack = Duration(hours: 1);

/// Ce que le contrôle trouve dans les relevés d'un ou de plusieurs capteurs.
class ReadingIssues {
  const ReadingIssues({this.duplicates = 0, this.outOfRange = 0, this.future = 0});

  /// Relevés à la même date qu'un autre du même capteur.
  final int duplicates;

  /// Température ou humidité impossibles.
  final int outOfRange;

  /// Relevés datés après maintenant.
  final int future;

  int get total => duplicates + outOfRange + future;

  ReadingIssues operator +(ReadingIssues pOther) => ReadingIssues(
    duplicates: duplicates + pOther.duplicates,
    outOfRange: outOfRange + pOther.outOfRange,
    future: future + pOther.future,
  );
}

bool _impossible(Reading pReading) =>
    pReading.temp.isNaN ||
    pReading.humidity.isNaN ||
    pReading.temp < checkTempMin ||
    pReading.temp > checkTempMax ||
    pReading.humidity < checkHumidityMin ||
    pReading.humidity > checkHumidityMax;

/// Compte les relevés douteux de [pReadings] à l'instant [pNow]. Un relevé n'est compté qu'une
/// fois, dans la première catégorie qui le concerne : futur, puis impossible, puis doublon.
ReadingIssues checkReadings(List<Reading> pReadings, DateTime pNow) {
  final vLimit = pNow.add(checkFutureSlack);
  final vSeen = <DateTime>{};
  var vFuture = 0;
  var vOut = 0;
  var vDuplicates = 0;
  for (final vReading in pReadings) {
    if (vReading.at.isAfter(vLimit)) {
      vFuture++;
    } else if (_impossible(vReading)) {
      vOut++;
    } else if (!vSeen.add(vReading.at)) {
      vDuplicates++;
    }
  }

  return ReadingIssues(duplicates: vDuplicates, outOfRange: vOut, future: vFuture);
}

/// Les relevés sans les douteux, dans l'ordre d'origine. Pour un doublon, le premier rencontré
/// est gardé.
List<Reading> repairedReadings(List<Reading> pReadings, DateTime pNow) {
  final vLimit = pNow.add(checkFutureSlack);
  final vSeen = <DateTime>{};

  return [
    for (final vReading in pReadings)
      if (!vReading.at.isAfter(vLimit) && !_impossible(vReading) && vSeen.add(vReading.at))
        vReading,
  ];
}
