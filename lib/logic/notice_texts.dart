/// Phrases des notifications (résumé du matin, bilans, conseils de demain, rappel de sauvegarde),
/// en français et en anglais. Le service d'arrière-plan n'a pas de contexte d'écran : ces textes
/// restent en Dart pur, choisis d'après la langue de l'apparence.
library;

abstract class NoticeTexts {
  const NoticeTexts();

  /// Textes de la langue demandée ; le français reste celui de départ.
  factory NoticeTexts.of(String pLanguage) =>
      pLanguage == 'en' ? const EnglishNoticeTexts() : const FrenchNoticeTexts();

  String get summaryTitle;
  String coldestRoom(String pRoom, String pTemp);
  String wettestRoom(String pRoom, String pHumidity);
  String get humidityFine;
  String roomsOutOfRange(int pCount);

  String get eveningTitle;
  String coldestOfDay(String pRoom, String pTemp, String pTime);
  String hottestOfDay(String pRoom, String pTemp, String pTime);
  String wettestOfDay(String pRoom, String pHumidity, String pTime);

  String get weeklyTitle;
  String weeklyMean(String pTemp, String pCompare);
  String weeklyCompare(String pDelta);
  String weeklyColdest(String pRoom, String pTemp);
  String weeklyBorderline(String pNames);

  String tomorrowFrost(String pTemp);
  String tomorrowHot(String pTemp);
  String tomorrowPreheat(int pMinutes);
  String tomorrow(String pLines);

  String get backupNever;
  String backupAge(int pDays);
}

class FrenchNoticeTexts extends NoticeTexts {
  const FrenchNoticeTexts();

  @override
  String get summaryTitle => 'Résumé de la maison';
  @override
  String coldestRoom(String pRoom, String pTemp) => 'Pièce la plus fraîche : $pRoom ($pTemp).';
  @override
  String wettestRoom(String pRoom, String pHumidity) =>
      'Pièce la plus humide : $pRoom ($pHumidity).';
  @override
  String get humidityFine => 'Humidité correcte partout.';
  @override
  String roomsOutOfRange(int pCount) =>
      "$pCount ${pCount == 1 ? 'pièce' : 'pièces'} hors de la plage d'humidité.";

  @override
  String get eveningTitle => 'Bilan de la journée';
  @override
  String coldestOfDay(String pRoom, String pTemp, String pTime) =>
      'Plus froid : $pRoom ($pTemp à $pTime).';
  @override
  String hottestOfDay(String pRoom, String pTemp, String pTime) =>
      'Plus chaud : $pRoom ($pTemp à $pTime).';
  @override
  String wettestOfDay(String pRoom, String pHumidity, String pTime) =>
      'Plus humide : $pRoom ($pHumidity à $pTime).';

  @override
  String get weeklyTitle => 'Bilan de la semaine';
  @override
  String weeklyMean(String pTemp, String pCompare) => 'Température moyenne : $pTemp$pCompare.';
  @override
  String weeklyCompare(String pDelta) => " ($pDelta par rapport à la semaine d'avant)";
  @override
  String weeklyBorderline(String pNames) =>
      'Signal à la limite depuis plusieurs jours : $pNames. Change-les de place ou ajoute un relais.';
  @override
  String weeklyColdest(String pRoom, String pTemp) =>
      'Pièce la plus fraîche : $pRoom ($pTemp en moyenne).';

  @override
  String tomorrowFrost(String pTemp) => 'gel annoncé ($pTemp au plus bas)';
  @override
  String tomorrowHot(String pTemp) => 'journée chaude annoncée ($pTemp)';
  @override
  String tomorrowPreheat(int pMinutes) =>
      "nuit plus froide que d'habitude, chauffer $pMinutes min plus tôt";
  @override
  String tomorrow(String pLines) => 'Demain : $pLines.';

  @override
  String get backupNever => 'Aucune sauvegarde faite depuis cet appareil.';
  @override
  String backupAge(int pDays) => 'Dernière sauvegarde il y a $pDays jours.';
}

class EnglishNoticeTexts extends NoticeTexts {
  const EnglishNoticeTexts();

  @override
  String get summaryTitle => 'Home summary';
  @override
  String coldestRoom(String pRoom, String pTemp) => 'Coolest room: $pRoom ($pTemp).';
  @override
  String wettestRoom(String pRoom, String pHumidity) => 'Most humid room: $pRoom ($pHumidity).';
  @override
  String get humidityFine => 'Humidity is fine everywhere.';
  @override
  String roomsOutOfRange(int pCount) =>
      '$pCount ${pCount == 1 ? 'room is' : 'rooms are'} outside the humidity range.';

  @override
  String get eveningTitle => "Today's report";
  @override
  String coldestOfDay(String pRoom, String pTemp, String pTime) =>
      'Coldest: $pRoom ($pTemp at $pTime).';
  @override
  String hottestOfDay(String pRoom, String pTemp, String pTime) =>
      'Warmest: $pRoom ($pTemp at $pTime).';
  @override
  String wettestOfDay(String pRoom, String pHumidity, String pTime) =>
      'Most humid: $pRoom ($pHumidity at $pTime).';

  @override
  String get weeklyTitle => "This week's report";
  @override
  String weeklyMean(String pTemp, String pCompare) => 'Average temperature: $pTemp$pCompare.';
  @override
  String weeklyCompare(String pDelta) => ' ($pDelta compared with the week before)';
  @override
  String weeklyBorderline(String pNames) =>
      'Borderline signal for several days: $pNames. Move them or add a relay.';
  @override
  String weeklyColdest(String pRoom, String pTemp) => 'Coolest room: $pRoom ($pTemp on average).';

  @override
  String tomorrowFrost(String pTemp) => 'frost expected ($pTemp at the lowest)';
  @override
  String tomorrowHot(String pTemp) => 'hot day expected ($pTemp)';
  @override
  String tomorrowPreheat(int pMinutes) =>
      'colder night than usual, start heating $pMinutes min earlier';
  @override
  String tomorrow(String pLines) => 'Tomorrow: $pLines.';

  @override
  String get backupNever => 'No backup has been made from this device.';
  @override
  String backupAge(int pDays) => 'Last backup $pDays days ago.';
}
