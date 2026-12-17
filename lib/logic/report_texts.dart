/// Phrases des rapports PDF (pièces, semaine, mois, année, saisons, journal de chantier, fiche de
/// pièce), en français ou en anglais selon la langue de l'appli. En Dart pur : les rapports se
/// construisent aussi hors de l'écran.
library;

class ReportTexts {
  const ReportTexts(this.language);

  final String language;

  bool get _en => language.startsWith('en');

  /// Nombre à une décimale, virgule en français, point en anglais.
  String number(double pValue) {
    final vText = pValue.toStringAsFixed(1);

    return _en ? vText : vText.replaceAll('.', ',');
  }

  /// Montant à deux décimales.
  String money(double pValue) {
    final vText = pValue.toStringAsFixed(2);

    return _en ? vText : vText.replaceAll('.', ',');
  }

  String monthName(int pMonth) => (_en
      ? const [
          'January', 'February', 'March', 'April', 'May', 'June', //
          'July', 'August', 'September', 'October', 'November', 'December',
        ]
      : const [
          'janvier', 'février', 'mars', 'avril', 'mai', 'juin', //
          'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
        ])[pMonth - 1];

  String get curveLegend => _en ? 'Mean temperature per day' : 'Température moyenne par jour';
  String get houseReport => _en ? 'House report' : 'Bilan de la maison';
  String madeOn(String pDate) => _en ? 'Made on $pDate' : 'Établi le $pDate';
  String madeOnSheet(String pDate) => _en ? 'Made on $pDate' : 'Établie le $pDate';
  String now(String pTemp, int pHumidity) =>
      _en ? 'Now: $pTemp, humidity $pHumidity%' : 'Maintenant : $pTemp, humidité $pHumidity %';
  String noReadingDays(int pDays) => _en
      ? 'No reading over the last $pDays days.'
      : 'Pas de relevé sur les $pDays derniers jours.';
  String lastDays(int pDays, String pMin, String pMax, int pHumMin, int pHumMax) => _en
      ? 'Last $pDays days: from $pMin to $pMax, humidity from $pHumMin to $pHumMax%'
      : '$pDays derniers jours : de $pMin à $pMax, humidité de $pHumMin à $pHumMax %';

  String monthReport(int pMonth, int pYear) =>
      _en ? '${monthName(pMonth)} $pYear report' : 'Rapport de ${monthName(pMonth)} $pYear';
  String weekReport(String pStart, String pEnd) =>
      _en ? 'Report for the week of $pStart to $pEnd' : 'Rapport de la semaine du $pStart au $pEnd';
  String yearReport(int pYear) => _en ? '$pYear report' : 'Bilan de l\'année $pYear';

  String get heating => _en ? 'Heating' : 'Chauffage';
  String aboutEuros(String pAmount) => _en ? 'About $pAmount EUR' : 'Environ $pAmount EUR';
  String clims(String pAmount) => _en ? 'AC $pAmount EUR' : 'clims $pAmount EUR';
  String stove(String pAmount) => _en ? 'stove $pAmount EUR' : 'poêle $pAmount EUR';
  String get allMonths => _en ? 'All twelve months are counted.' : 'Les douze mois sont chiffrés.';
  String someMonths(int pMonths, int pDays) => _en
      ? '$pMonths months of 12 counted: the app keeps only $pDays days of running.'
      : '$pMonths mois sur 12 chiffrés : l\'appli ne garde que $pDays jours de marche.';

  String get siteExpenses => _en ? 'Work expenses' : 'Dépenses de chantier';
  String total(String pAmount) => _en ? 'Total: $pAmount EUR' : 'Total : $pAmount EUR';
  String roomEuros(String pRoom, String pAmount) =>
      _en ? '$pRoom: $pAmount EUR' : '$pRoom : $pAmount EUR';

  String get rooms => _en ? 'Rooms' : 'Pièces';
  String get noReadingMonth => _en ? 'No reading this month.' : 'Aucun relevé ce mois-ci.';
  String get noReadingWeek => _en ? 'No reading this week.' : 'Aucun relevé cette semaine.';
  String get noReadingYear => _en ? 'No reading this year.' : 'Aucun relevé cette année.';
  String roomMean(String pRoom, String pMean, String pMin, String pMax, int pHumidity) => _en
      ? '$pRoom: mean $pMean (from $pMin to $pMax), humidity $pHumidity%'
      : '$pRoom : moyenne $pMean (de $pMin à $pMax), humidité $pHumidity %';
  String weekDelta(String pDelta) =>
      _en ? ', $pDelta vs the week before' : ', $pDelta sur la semaine d\'avant';
  String warmCold(int pWarmest, int pColdest) => _en
      ? ', warmest in ${monthName(pWarmest)}, coldest in ${monthName(pColdest)}'
      : ', le plus chaud en ${monthName(pWarmest)}, le plus froid en ${monthName(pColdest)}';

  String get monthNotes => _en ? 'Notes of the month' : 'Notes du mois';
  String get weekNotes => _en ? 'Notes of the week' : 'Notes de la semaine';
  String get yearNotes => _en ? 'Notes of the year' : 'Notes de l\'année';
  String get notes => _en ? 'Notes' : 'Notes';
  String get noNote => _en ? 'No note.' : 'Aucune note.';
  String dated(String pDate, String pText) => _en ? '$pDate: $pText' : '$pDate : $pText';

  String get seasons => _en ? 'Heating seasons' : 'Saisons de chauffe';
  String get noSeason => _en ? 'No season kept yet.' : 'Aucune saison gardée pour l\'instant.';
  String seasonLine(int pDays, String pClim, String pStove, String? pCost) => _en
      ? '$pDays days recorded: $pClim h of AC, $pStove h of stove'
            '${pCost == null ? '' : ', about $pCost EUR'}'
      : '$pDays jours relevés : $pClim h de clim, $pStove h de poêle'
            '${pCost == null ? '' : ', environ $pCost EUR'}';
  String seasonGoal(String pAmount) => _en
      ? 'Season spending goal: $pAmount EUR'
      : 'Objectif de dépense de la saison : $pAmount EUR';

  String get siteJournal => _en ? 'Work journal' : 'Journal de chantier';
  String get noEntry => _en ? 'No entry.' : 'Aucune entrée.';

  String roomTitle(String pRoom) => _en ? 'Room: $pRoom' : 'Pièce : $pRoom';
  String level(String pFloor) => _en ? 'Level: $pFloor' : 'Niveau : $pFloor';
  String get noSize => _en ? 'Area and height not given.' : 'Surface et hauteur non renseignées.';
  String area(String pValue) => _en ? 'Area $pValue m²' : 'Surface $pValue m²';
  String ceiling(String pValue) =>
      _en ? 'ceiling height $pValue m' : 'hauteur sous plafond $pValue m';
  String volume(String pValue) => _en ? 'volume $pValue m³' : 'volume $pValue m³';
  String sensors(String pList) => _en ? 'Sensors: $pList' : 'Capteurs : $pList';
  String get measures => _en ? 'Readings' : 'Mesures';
  String get noRecent => _en ? 'No recent reading.' : 'Pas de relevé récent.';
  String sheetRange(int pDays, String pMin, String pMax, String pMean, int pCount) => _en
      ? 'Last $pDays days: from $pMin to $pMax, mean $pMean ($pCount readings)'
      : '$pDays derniers jours : de $pMin à $pMax, moyenne $pMean ($pCount relevés)';
  String get siteBudget => _en ? 'Work budget' : 'Budget du chantier';
  String budgetItem(String pDate, String pLabel, String pAmount) =>
      _en ? '$pDate: $pLabel, $pAmount EUR' : '$pDate : $pLabel, $pAmount EUR';
  String budgetLeft(String pPlanned, String pLeft) => _en
      ? 'Planned budget: $pPlanned EUR, $pLeft EUR left'
      : 'Budget prévu : $pPlanned EUR, reste $pLeft EUR';
  String budgetOver(String pPlanned, String pOver) => _en
      ? 'Planned budget: $pPlanned EUR, over by $pOver EUR'
      : 'Budget prévu : $pPlanned EUR, dépassé de $pOver EUR';
}
