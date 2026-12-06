/// Bilan des pièces en PDF : un petit écrivain de PDF sans dépendance (texte, traits, courbes) et
/// la mise en page du bilan. Une page A4 porte quatre pièces, avec la courbe de température des
/// quatorze derniers jours.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'annual_report.dart';
import 'climate_stats.dart';
import 'house.dart';
import 'heating_more.dart';
import 'month_heating.dart';
import 'monthly_report.dart';
import 'pellet_runs.dart' show keptRunDays;
import 'notes.dart';
import 'room_sheet.dart';
import 'site_budget.dart';
import 'site_journal.dart';
import 'units.dart';
import 'reading.dart';
import 'weekly_report.dart';
import 'rooms.dart';

/// Nombre de jours montrés sur la courbe et dans les extrêmes.
const reportDays = 14;

/// Une pièce du bilan : mesures du moment, extrêmes sur [reportDays] jours et moyenne par jour.
class RoomReport {
  const RoomReport({
    required this.room,
    required this.floor,
    required this.temp,
    required this.humidity,
    required this.minTemp,
    required this.maxTemp,
    required this.minHumidity,
    required this.maxHumidity,
    required this.days,
  });

  final String room;
  final int? floor;
  final double temp;
  final double humidity;
  final double? minTemp;
  final double? maxTemp;
  final double? minHumidity;
  final double? maxHumidity;
  final List<DayAverage> days;
}

/// Bilans des pièces rangées, de la plus froide à la plus chaude. Les extrêmes et la courbe
/// regroupent les relevés de tous les capteurs de la pièce.
List<RoomReport> buildRoomReports(List<Sensor> pSensors, House pHouse, DateTime pNow) {
  final vFrom = DateTime(pNow.year, pNow.month, pNow.day - (reportDays - 1));
  final rReports = <RoomReport>[];
  for (final vRoom in roomStatuses(pSensors, pHouse)) {
    final vReadings = [
      for (final vSensor in pSensors)
        if (vRoom.sensors.contains(vSensor.name))
          for (final vReading in vSensor.readings)
            if (!vReading.at.isBefore(vFrom)) vReading,
    ];
    double? vMin(Iterable<double> pValues) =>
        pValues.isEmpty ? null : pValues.reduce((pA, pB) => pA < pB ? pA : pB);
    double? vMax(Iterable<double> pValues) =>
        pValues.isEmpty ? null : pValues.reduce((pA, pB) => pA > pB ? pA : pB);
    rReports.add(
      RoomReport(
        room: vRoom.room,
        floor: vRoom.floor,
        temp: vRoom.temp,
        humidity: vRoom.humidity,
        minTemp: vMin(vReadings.map((pR) => pR.temp)),
        maxTemp: vMax(vReadings.map((pR) => pR.temp)),
        minHumidity: vMin(vReadings.map((pR) => pR.humidity)),
        maxHumidity: vMax(vReadings.map((pR) => pR.humidity)),
        days: dailyAverages(vReadings),
      ),
    );
  }

  return rReports;
}

const _pageWidth = 595.0;
const _pageHeight = 842.0;
const _margin = 50.0;
const _blockHeight = 170.0;
const _roomsPerPage = 4;

/// Hauteur du cadre d'une courbe.
const _curveHeight = 90.0;

String _number(double pValue) => pValue.toStringAsFixed(1).replaceAll('.', ',');

/// Température en °C écrite dans l'unité choisie : « 21,5 °C » ou « 70,7 °F ».
String _temp(Units pUnits, double pCelsius) =>
    '${_number(pUnits.fromCelsius(pCelsius))} ${pUnits.symbol}';

/// Nombre seul, dans l'unité choisie, pour une borne suivie de l'unité d'une autre valeur.
String _tempNumber(Units pUnits, double pCelsius) => _number(pUnits.fromCelsius(pCelsius));

String _money(double pValue) => pValue.toStringAsFixed(2).replaceAll('.', ',');

/// Caractères hors du jeu Latin-1 de la police standard, ramenés à un équivalent simple.
String _latin1Safe(String pText) {
  const vMap = {'’': "'", '‘': "'", '–': '-', '—': '-', '…': '...', '«': '"', '»': '"'};
  final vBuffer = StringBuffer();
  for (final vRune in pText.runes) {
    final vChar = String.fromCharCode(vRune);
    vBuffer.write(vRune < 256 ? vChar : (vMap[vChar] ?? '?'));
  }

  return vBuffer.toString();
}

String _escape(String pText) =>
    _latin1Safe(pText).replaceAll(r'\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');

/// Contenu d'une page : opérateurs PDF accumulés.
class _PageContent {
  final _ops = StringBuffer();

  /// Texte à la position [pX], [pY] (origine en bas à gauche), en police normale ou grasse.
  void text(String pText, double pX, double pY, {double pSize = 10, bool pBold = false}) {
    _ops.writeln(
      'BT /${pBold ? 'F2' : 'F1'} $pSize Tf ${_f(pX)} ${_f(pY)} Td (${_escape(pText)}) Tj ET',
    );
  }

  void rect(double pX, double pY, double pW, double pH) =>
      _ops.writeln('0.75 G ${_f(pX)} ${_f(pY)} ${_f(pW)} ${_f(pH)} re S');

  void polyline(List<(double, double)> pPoints) {
    if (pPoints.length < 2) {
      return;
    }
    _ops.writeln('0.85 0.45 0.05 RG 1.5 w ${_f(pPoints.first.$1)} ${_f(pPoints.first.$2)} m');
    for (final (vX, vY) in pPoints.skip(1)) {
      _ops.writeln('${_f(vX)} ${_f(vY)} l');
    }
    _ops.writeln('S 0 G 1 w');
  }

  String get operators => _ops.toString();
}

String _f(double pValue) => pValue.toStringAsFixed(2);

void _drawRoom(_PageContent pPage, RoomReport pRoom, double pTop, Units pUnits) {
  pPage.text(pRoom.room, _margin, pTop - 14, pSize: 13, pBold: true);
  pPage.text(
    'Maintenant : ${_temp(pUnits, pRoom.temp)}, humidité ${pRoom.humidity.round()} %',
    _margin,
    pTop - 30,
  );
  final vMin = pRoom.minTemp;
  final vMax = pRoom.maxTemp;
  if (vMin == null || vMax == null) {
    pPage.text('Pas de relevé sur les $reportDays derniers jours.', _margin, pTop - 46);

    return;
  }
  pPage.text(
    '$reportDays derniers jours : de ${_tempNumber(pUnits, vMin)} à ${_temp(pUnits, vMax)}, '
    'humidité de ${pRoom.minHumidity!.round()} à ${pRoom.maxHumidity!.round()} %',
    _margin,
    pTop - 46,
  );
  final vDays = pRoom.days.length > reportDays
      ? pRoom.days.sublist(pRoom.days.length - reportDays)
      : pRoom.days;
  _drawCurve(pPage, vDays, pTop - 56, pUnits);
}

/// Courbe de la température moyenne par jour dans un cadre de 90 points de haut dont le haut est à
/// [pBoxTop] ; [pDays] n'est pas vide.
void _drawCurve(_PageContent pPage, List<DayAverage> pDays, double pBoxTop, Units pUnits) {
  final vWidth = _pageWidth - 2 * _margin;
  final vBoxTop = pBoxTop;
  const vBoxHeight = _curveHeight;
  final vBoxBottom = vBoxTop - vBoxHeight;
  pPage.rect(_margin, vBoxBottom, vWidth, vBoxHeight);
  final vDays = pDays;
  final vLow = vDays.map((pD) => pD.temp).reduce((pA, pB) => pA < pB ? pA : pB);
  final vHigh = vDays.map((pD) => pD.temp).reduce((pA, pB) => pA > pB ? pA : pB);
  final vSpan = vHigh - vLow < 1 ? 1.0 : vHigh - vLow;
  final vStepX = vDays.length > 1 ? (vWidth - 20) / (vDays.length - 1) : 0.0;
  pPage.polyline([
    for (final (vIndex, vDay) in vDays.indexed)
      (
        _margin + 10 + vIndex * vStepX,
        vBoxBottom + 8 + (vDay.temp - vLow) / vSpan * (vBoxHeight - 16),
      ),
  ]);
  pPage.text(_temp(pUnits, vHigh), _margin + 4, vBoxTop - 10, pSize: 7);
  pPage.text(_temp(pUnits, vLow), _margin + 4, vBoxBottom + 3, pSize: 7);
  pPage.text('Température moyenne par jour', _margin + vWidth - 130, vBoxBottom - 10, pSize: 7);
}

/// PDF du bilan : titre et date sur la première page, quatre pièces par page.
Uint8List buildReportPdf(List<RoomReport> pRooms, DateTime pNow, {Units? pUnits}) {
  final vUnits = pUnits ?? Units();
  final vPages = <_PageContent>[];
  for (var vStart = 0; vStart == 0 || vStart < pRooms.length; vStart += _roomsPerPage) {
    final vPage = _PageContent();
    var vTop = _pageHeight - _margin;
    if (vStart == 0) {
      vPage.text('Bilan de la maison', _margin, vTop - 18, pSize: 20, pBold: true);
      final vDate =
          '${pNow.day.toString().padLeft(2, '0')}/${pNow.month.toString().padLeft(2, '0')}/'
          '${pNow.year}';
      vPage.text('Établi le $vDate', _margin, vTop - 36);
      vTop -= 60;
    }
    for (final vRoom in pRooms.skip(vStart).take(_roomsPerPage)) {
      _drawRoom(vPage, vRoom, vTop, vUnits);
      vTop -= _blockHeight;
    }
    vPages.add(vPage);
  }

  return _assemble(vPages);
}

/// Assemble les pages en un fichier PDF : catalogue, pages, deux polices et un contenu par page.
Uint8List _assemble(List<_PageContent> pPages) {
  // Objets : 1 catalogue, 2 pages, 3 et 4 polices, puis (page, contenu) pour chaque page
  final vObjects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [${[for (var vI = 0; vI < pPages.length; vI++) '${5 + vI * 2} 0 R'].join(' ')}] /Count ${pPages.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
  ];
  for (final (vIndex, vPage) in pPages.indexed) {
    final vContentNumber = 6 + vIndex * 2;
    final vLength = latin1.encode(vPage.operators).length;
    vObjects
      ..add(
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $_pageWidth $_pageHeight] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents $vContentNumber 0 R >>',
      )
      ..add('<< /Length $vLength >>\nstream\n${vPage.operators}endstream');
  }

  final vOut = BytesBuilder();
  final vOffsets = <int>[];
  void vWrite(String pText) => vOut.add(latin1.encode(pText));
  vWrite('%PDF-1.4\n');
  for (final (vIndex, vBody) in vObjects.indexed) {
    vOffsets.add(vOut.length);
    vWrite('${vIndex + 1} 0 obj\n$vBody\nendobj\n');
  }
  final vXref = vOut.length;
  vWrite('xref\n0 ${vObjects.length + 1}\n0000000000 65535 f \n');
  for (final vOffset in vOffsets) {
    vWrite('${vOffset.toString().padLeft(10, '0')} 00000 n \n');
  }
  vWrite('trailer\n<< /Size ${vObjects.length + 1} /Root 1 0 R >>\nstartxref\n$vXref\n%%EOF\n');

  return vOut.toBytes();
}

const _monthNames = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

/// Texte qui coule de haut en bas sur des pages A4 : retour à la ligne vers 95 caractères et saut
/// de page en bas.
class _TextFlow {
  _TextFlow(String pTitle, String pSubtitle, {Units? pUnits}) : units = pUnits ?? Units() {
    pages.add(_current);
    _current.text(pTitle, _margin, _y - 18, pSize: 20, pBold: true);
    _current.text(pSubtitle, _margin, _y - 36);
    _y -= 66;
  }

  final Units units;
  final pages = <_PageContent>[];
  var _current = _PageContent();
  var _y = _pageHeight - _margin;

  void gap(double pHeight) => _y -= pHeight;

  /// Courbe de la température moyenne par jour, sur une page à elle si elle ne tient pas.
  void curve(List<DayAverage> pDays) {
    if (pDays.isEmpty) {
      return;
    }
    if (_y < _margin + _curveHeight + 30) {
      _current = _PageContent();
      pages.add(_current);
      _y = _pageHeight - _margin;
    }
    _drawCurve(_current, pDays, _y, units);
    _y -= _curveHeight + 24;
  }

  void line(String pText, {bool pBold = false, double pSize = 10}) {
    for (final vPart in _wrap(pText, pBold || pSize > 10 ? 70 : 95)) {
      if (_y < _margin + 20) {
        _current = _PageContent();
        pages.add(_current);
        _y = _pageHeight - _margin;
      }
      _current.text(vPart, _margin, _y, pBold: pBold, pSize: pSize);
      _y -= pSize + 6;
    }
  }
}

/// Coupe [pText] aux espaces en lignes de [pWidth] caractères au plus ; un mot plus long reste entier.
List<String> _wrap(String pText, int pWidth) {
  final rLines = <String>[];
  var vLine = '';
  for (final vWord in pText.split(' ')) {
    if (vLine.isNotEmpty && vLine.length + 1 + vWord.length > pWidth) {
      rLines.add(vLine);
      vLine = vWord;
    } else {
      vLine = vLine.isEmpty ? vWord : '$vLine $vWord';
    }
  }
  rLines.add(vLine);

  return rLines;
}

/// PDF du rapport d'un mois : une ligne par pièce (température moyenne et extrêmes, humidité
/// moyenne), puis les notes du mois.
Uint8List buildMonthlyReportPdf(
  MonthlyReport pReport,
  DateTime pNow, {
  MonthHeating? pHeating,
  List<BudgetItem> pExpenses = const [],
  Units? pUnits,
}) {
  final vUnits = pUnits ?? Units();
  final vFlow = _TextFlow(
    'Rapport de ${_monthNames[pReport.month.month - 1]} ${pReport.month.year}',
    'Établi le ${_date(pNow)}',
    pUnits: vUnits,
  );
  if (pHeating != null) {
    vFlow
      ..line('Chauffage', pBold: true, pSize: 13)
      ..line(
        [
          'Environ ${_number(pHeating.total)} EUR',
          if (pHeating.clim != null) 'clims ${_number(pHeating.clim!)} EUR',
          if (pHeating.stove != null) 'poêle ${_number(pHeating.stove!)} EUR',
        ].join(', '),
      )
      ..gap(10);
  }
  if (pExpenses.isNotEmpty) {
    vFlow
      ..line('Dépenses de chantier', pBold: true, pSize: 13)
      ..line(
        'Total : ${_money(pExpenses.fold<double>(0, (pSum, pItem) => pSum + pItem.amount))} EUR',
      );
    final vRooms = totalsByRoom(pExpenses);
    for (final vRoom in (vRooms.keys.toList()..sort())) {
      vFlow.line('$vRoom : ${_money(vRooms[vRoom]!)} EUR');
    }
    vFlow.gap(10);
  }
  vFlow.line('Pièces', pBold: true, pSize: 13);
  if (pReport.rooms.isEmpty) {
    vFlow.line('Aucun relevé ce mois-ci.');
  }
  for (final vRoom in pReport.rooms) {
    vFlow.line(
      '${vRoom.room} : moyenne ${_temp(vUnits, vRoom.meanTemp)} '
      '(de ${_tempNumber(vUnits, vRoom.minTemp)} à ${_tempNumber(vUnits, vRoom.maxTemp)}), '
      'humidité ${vRoom.meanHumidity.round()} %',
    );
  }
  vFlow
    ..gap(10)
    ..line('Notes du mois', pBold: true, pSize: 13);
  if (pReport.notes.isEmpty) {
    vFlow.line('Aucune note.');
  }
  for (final HouseNote vNote in pReport.notes) {
    vFlow.line('${_date(vNote.at)}${vNote.room == null ? '' : ' ${vNote.room}'} : ${vNote.text}');
  }

  return _assemble(vFlow.pages);
}

/// PDF du rapport d'une semaine : une ligne par pièce (moyenne, extrêmes, humidité, écart avec la
/// semaine d'avant), puis les notes de la semaine.
Uint8List buildWeeklyReportPdf(WeeklyReport pReport, DateTime pNow, {Units? pUnits}) {
  final vUnits = pUnits ?? Units();
  final vEnd = DateTime(pReport.start.year, pReport.start.month, pReport.start.day + 6);
  final vFlow = _TextFlow(
    'Rapport de la semaine du ${_date(pReport.start)} au ${_date(vEnd)}',
    'Établi le ${_date(pNow)}',
    pUnits: vUnits,
  )..line('Pièces', pBold: true, pSize: 13);
  if (pReport.rooms.isEmpty) {
    vFlow.line('Aucun relevé cette semaine.');
  }
  for (final vRoom in pReport.rooms) {
    final vDelta = vRoom.delta;
    vFlow.line(
      '${vRoom.room} : moyenne ${_temp(vUnits, vRoom.meanTemp)} '
      '(de ${_tempNumber(vUnits, vRoom.minTemp)} à ${_tempNumber(vUnits, vRoom.maxTemp)}), '
      'humidité ${vRoom.meanHumidity.round()} %'
      '${vDelta == null ? '' : ', ${vDelta >= 0 ? '+' : '-'}${_number(vUnits.deltaFromCelsius(vDelta.abs()))} ${vUnits.symbol} sur la semaine d\'avant'}',
    );
  }
  vFlow
    ..gap(10)
    ..line('Notes de la semaine', pBold: true, pSize: 13);
  if (pReport.notes.isEmpty) {
    vFlow.line('Aucune note.');
  }
  for (final HouseNote vNote in pReport.notes) {
    vFlow.line('${_date(vNote.at)}${vNote.room == null ? '' : ' ${vNote.room}'} : ${vNote.text}');
  }

  return _assemble(vFlow.pages);
}

/// PDF du bilan d'une année : chauffage des mois chiffrables, dépenses de chantier par pièce, une
/// ligne par pièce (moyenne, extrêmes, humidité, mois le plus chaud et le plus froid), puis les notes.
Uint8List buildAnnualReportPdf(AnnualReport pReport, DateTime pNow, {Units? pUnits}) {
  final vUnits = pUnits ?? Units();
  final vFlow = _TextFlow(
    'Bilan de l\'année ${pReport.year}',
    'Établi le ${_date(pNow)}',
    pUnits: vUnits,
  );
  final vHeating = pReport.heating;
  if (vHeating != null) {
    vFlow
      ..line('Chauffage', pBold: true, pSize: 13)
      ..line(
        [
          'Environ ${_number(vHeating.total)} EUR',
          if (vHeating.clim != null) 'clims ${_number(vHeating.clim!)} EUR',
          if (vHeating.stove != null) 'poêle ${_number(vHeating.stove!)} EUR',
        ].join(', '),
      )
      ..line(
        vHeating.months == 12
            ? 'Les douze mois sont chiffrés.'
            : '${vHeating.months} mois sur 12 chiffrés : l\'appli ne garde que '
                  '$keptRunDays jours de marche.',
      )
      ..gap(10);
  }
  if (pReport.expenses.isNotEmpty) {
    vFlow
      ..line('Dépenses de chantier', pBold: true, pSize: 13)
      ..line(
        'Total : ${_money(pReport.expenses.fold<double>(0, (pSum, pItem) => pSum + pItem.amount))}'
        ' EUR',
      );
    final vRooms = totalsByRoom(pReport.expenses);
    for (final vRoom in (vRooms.keys.toList()..sort())) {
      vFlow.line('$vRoom : ${_money(vRooms[vRoom]!)} EUR');
    }
    vFlow.gap(10);
  }
  vFlow.line('Pièces', pBold: true, pSize: 13);
  if (pReport.rooms.isEmpty) {
    vFlow.line('Aucun relevé cette année.');
  }
  for (final vRoom in pReport.rooms) {
    vFlow.line(
      '${vRoom.room} : moyenne ${_temp(vUnits, vRoom.meanTemp)} '
      '(de ${_tempNumber(vUnits, vRoom.minTemp)} à ${_tempNumber(vUnits, vRoom.maxTemp)}), '
      'humidité ${vRoom.meanHumidity.round()} %, '
      'le plus chaud en ${_monthNames[vRoom.warmestMonth - 1]}, '
      'le plus froid en ${_monthNames[vRoom.coldestMonth - 1]}',
    );
  }
  vFlow
    ..gap(10)
    ..line('Notes de l\'année', pBold: true, pSize: 13);
  if (pReport.notes.isEmpty) {
    vFlow.line('Aucune note.');
  }
  for (final HouseNote vNote in pReport.notes) {
    vFlow.line('${_date(vNote.at)}${vNote.room == null ? '' : ' ${vNote.room}'} : ${vNote.text}');
  }

  return _assemble(vFlow.pages);
}

/// PDF du bilan des saisons de chauffe gardées : jours relevés, heures de clim et de poêle et coût
/// de chacune, de la plus ancienne à la plus récente, avec l'objectif de dépense s'il existe.
Uint8List buildSeasonReportPdf(SeasonData pData, DateTime pNow) {
  final vFlow = _TextFlow('Saisons de chauffe', 'Établi le ${_date(pNow)}');
  if (pData.seasons.isEmpty) {
    vFlow.line('Aucune saison gardée pour l\'instant.');
  }
  final vKeys = pData.seasons.keys.toList()..sort();
  for (final vKey in vKeys) {
    final vSeason = pData.seasons[vKey]!;
    vFlow
      ..line('$vKey-${int.parse(vKey) + 1}', pBold: true, pSize: 13)
      ..line(
        '${vSeason.days} jours relevés : ${_number(vSeason.climHours)} h de clim, '
        '${_number(vSeason.stoveHours)} h de poêle'
        '${vSeason.cost == null ? '' : ', environ ${_number(vSeason.cost!)} EUR'}',
      )
      ..gap(6);
  }
  if (pData.goal != null) {
    vFlow.line('Objectif de dépense de la saison : ${_number(pData.goal!)} EUR');
  }

  return _assemble(vFlow.pages);
}

/// PDF du journal de chantier : une ligne par entrée, du plus ancien au plus récent. [pDryingLabel]
/// est le texte d'un début de suivi du séchage.
Uint8List buildSiteJournalPdf(
  List<SiteEntry> pEntries,
  DateTime pNow, {
  required String pDryingLabel,
}) {
  final vFlow = _TextFlow('Journal de chantier', 'Établi le ${_date(pNow)}');
  if (pEntries.isEmpty) {
    vFlow.line('Aucune entrée.');
  }
  for (final vEntry in pEntries) {
    vFlow.line(
      '${_date(vEntry.at)} ${vEntry.room ?? ''} : '
      '${vEntry.kind == SiteKind.drying ? pDryingLabel : vEntry.text}',
    );
  }

  return _assemble(vFlow.pages);
}

/// PDF d'une fiche de pièce, à imprimer ou à donner pour un devis : niveau, surface, hauteur et
/// volume, capteurs, mesures de la semaine, courbe de la température moyenne par jour ([pDays]) et
/// notes. Les nombres sont donnés au dixième, dans l'unité choisie (°C par défaut).
Uint8List buildRoomSheetPdf(
  RoomSheet pSheet,
  DateTime pNow, {
  List<DayAverage> pDays = const [],
  List<BudgetItem> pBudget = const [],
  double? pPlanned,
  Units? pUnits,
}) {
  final vUnits = pUnits ?? Units();
  final vFlow = _TextFlow(
    'Pièce : ${pSheet.room}',
    'Établie le ${_date(pNow)}',
    pUnits: vUnits,
  );
  if (pSheet.floor != null) {
    vFlow.line('Niveau : ${pSheet.floor}');
  }
  final vArea = pSheet.area;
  final vCeiling = pSheet.ceiling;
  vFlow.line(
    vArea == null && vCeiling == null
        ? 'Surface et hauteur non renseignées.'
        : [
            if (vArea != null) 'Surface ${_number(vArea)} m²',
            if (vCeiling != null) 'hauteur sous plafond ${_number(vCeiling)} m',
            if (pSheet.volume != null) 'volume ${_number(pSheet.volume!)} m³',
          ].join(', '),
  );
  vFlow.line('Capteurs : ${pSheet.sensors.join(', ')}');
  vFlow.gap(8);
  vFlow.line('Mesures', pBold: true, pSize: 13);
  vFlow.line(
    pSheet.temp == null
        ? 'Pas de relevé récent.'
        : 'Maintenant : ${_temp(vUnits, pSheet.temp!)}, humidité ${pSheet.humidity!.round()} %',
  );
  if (pSheet.tempMin != null) {
    vFlow.line(
      '${pSheet.days} derniers jours : de ${_tempNumber(vUnits, pSheet.tempMin!)} à ${_temp(vUnits, pSheet.tempMax!)}, '
      'moyenne ${_temp(vUnits, pSheet.tempMean!)} (${pSheet.readingCount} relevés)',
    );
  }
  vFlow.gap(6);
  vFlow.curve(pDays);
  vFlow.gap(8);
  vFlow.line('Notes', pBold: true, pSize: 13);
  if (pSheet.notes.isEmpty) {
    vFlow.line('Aucune note.');
  }
  for (final vNote in pSheet.notes.reversed) {
    vFlow.line('${_date(vNote.at)} : ${vNote.text}');
  }
  if (pBudget.isNotEmpty || pPlanned != null) {
    vFlow.gap(8);
    vFlow.line('Budget du chantier', pBold: true, pSize: 13);
    for (final vItem in pBudget) {
      vFlow.line('${_date(vItem.at)} : ${vItem.label}, ${_money(vItem.amount)} EUR');
    }
    final vSpent = pBudget.fold<double>(0, (pSum, pItem) => pSum + pItem.amount);
    vFlow.line('Total : ${_money(vSpent)} EUR');
    if (pPlanned != null) {
      vFlow.line(
        vSpent <= pPlanned
            ? 'Budget prévu : ${_money(pPlanned)} EUR, reste ${_money(pPlanned - vSpent)} EUR'
            : 'Budget prévu : ${_money(pPlanned)} EUR, dépassé de ${_money(vSpent - pPlanned)} EUR',
      );
    }
  }

  return _assemble(vFlow.pages);
}

String _date(DateTime pAt) =>
    '${pAt.day.toString().padLeft(2, '0')}/${pAt.month.toString().padLeft(2, '0')}/${pAt.year}';
