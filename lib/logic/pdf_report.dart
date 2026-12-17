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
import 'report_texts.dart';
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

/// Phrases du rapport dans la langue des unités choisies.
ReportTexts _texts(Units pUnits) => ReportTexts(pUnits.locale);

/// Température en °C écrite dans l'unité choisie : « 21,5 °C » ou « 70.7 °F ».
String _temp(Units pUnits, double pCelsius) =>
    '${_texts(pUnits).number(pUnits.fromCelsius(pCelsius))} ${pUnits.symbol}';

/// Nombre seul, dans l'unité choisie, pour une borne suivie de l'unité d'une autre valeur.
String _tempNumber(Units pUnits, double pCelsius) =>
    _texts(pUnits).number(pUnits.fromCelsius(pCelsius));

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
  final vT = _texts(pUnits);
  pPage.text(pRoom.room, _margin, pTop - 14, pSize: 13, pBold: true);
  pPage.text(vT.now(_temp(pUnits, pRoom.temp), pRoom.humidity.round()), _margin, pTop - 30);
  final vMin = pRoom.minTemp;
  final vMax = pRoom.maxTemp;
  if (vMin == null || vMax == null) {
    pPage.text(vT.noReadingDays(reportDays), _margin, pTop - 46);

    return;
  }
  pPage.text(
    vT.lastDays(
      reportDays,
      _tempNumber(pUnits, vMin),
      _temp(pUnits, vMax),
      pRoom.minHumidity!.round(),
      pRoom.maxHumidity!.round(),
    ),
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
  pPage.text(_texts(pUnits).curveLegend, _margin + vWidth - 130, vBoxBottom - 10, pSize: 7);
}

/// PDF du bilan : titre et date sur la première page, quatre pièces par page.
Uint8List buildReportPdf(List<RoomReport> pRooms, DateTime pNow, {Units? pUnits}) {
  final vUnits = pUnits ?? Units();
  final vPages = <_PageContent>[];
  for (var vStart = 0; vStart == 0 || vStart < pRooms.length; vStart += _roomsPerPage) {
    final vPage = _PageContent();
    var vTop = _pageHeight - _margin;
    if (vStart == 0) {
      vPage.text(_texts(vUnits).houseReport, _margin, vTop - 18, pSize: 20, pBold: true);
      vPage.text(_texts(vUnits).madeOn(_date(pNow)), _margin, vTop - 36);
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
  final vT = _texts(vUnits);
  final vFlow = _TextFlow(
    vT.monthReport(pReport.month.month, pReport.month.year),
    vT.madeOn(_date(pNow)),
    pUnits: vUnits,
  );
  if (pHeating != null) {
    vFlow
      ..line(vT.heating, pBold: true, pSize: 13)
      ..line(
        [
          vT.aboutEuros(vT.number(pHeating.total)),
          if (pHeating.clim != null) vT.clims(vT.number(pHeating.clim!)),
          if (pHeating.stove != null) vT.stove(vT.number(pHeating.stove!)),
        ].join(', '),
      )
      ..gap(10);
  }
  if (pExpenses.isNotEmpty) {
    vFlow
      ..line(vT.siteExpenses, pBold: true, pSize: 13)
      ..line(vT.total(vT.money(pExpenses.fold<double>(0, (pSum, pItem) => pSum + pItem.amount))));
    final vRooms = totalsByRoom(pExpenses);
    for (final vRoom in (vRooms.keys.toList()..sort())) {
      vFlow.line(vT.roomEuros(vRoom, vT.money(vRooms[vRoom]!)));
    }
    vFlow.gap(10);
  }
  vFlow.line(vT.rooms, pBold: true, pSize: 13);
  if (pReport.rooms.isEmpty) {
    vFlow.line(vT.noReadingMonth);
  }
  for (final vRoom in pReport.rooms) {
    vFlow.line(
      vT.roomMean(
        vRoom.room,
        _temp(vUnits, vRoom.meanTemp),
        _tempNumber(vUnits, vRoom.minTemp),
        _tempNumber(vUnits, vRoom.maxTemp),
        vRoom.meanHumidity.round(),
      ),
    );
  }
  vFlow
    ..gap(10)
    ..line(vT.monthNotes, pBold: true, pSize: 13);
  if (pReport.notes.isEmpty) {
    vFlow.line(vT.noNote);
  }
  for (final HouseNote vNote in pReport.notes) {
    vFlow.line(
      vT.dated('${_date(vNote.at)}${vNote.room == null ? '' : ' ${vNote.room}'}', vNote.text),
    );
  }

  return _assemble(vFlow.pages);
}

/// PDF du rapport d'une semaine : une ligne par pièce (moyenne, extrêmes, humidité, écart avec la
/// semaine d'avant), puis les notes de la semaine.
Uint8List buildWeeklyReportPdf(WeeklyReport pReport, DateTime pNow, {Units? pUnits}) {
  final vUnits = pUnits ?? Units();
  final vEnd = DateTime(pReport.start.year, pReport.start.month, pReport.start.day + 6);
  final vT = _texts(vUnits);
  final vFlow = _TextFlow(
    vT.weekReport(_date(pReport.start), _date(vEnd)),
    vT.madeOn(_date(pNow)),
    pUnits: vUnits,
  )..line(vT.rooms, pBold: true, pSize: 13);
  if (pReport.rooms.isEmpty) {
    vFlow.line(vT.noReadingWeek);
  }
  for (final vRoom in pReport.rooms) {
    final vDelta = vRoom.delta;
    vFlow.line(
      vT.roomMean(
            vRoom.room,
            _temp(vUnits, vRoom.meanTemp),
            _tempNumber(vUnits, vRoom.minTemp),
            _tempNumber(vUnits, vRoom.maxTemp),
            vRoom.meanHumidity.round(),
          ) +
          (vDelta == null
              ? ''
              : vT.weekDelta(
                  '${vDelta >= 0 ? '+' : '-'}${vT.number(vUnits.deltaFromCelsius(vDelta.abs()))} '
                  '${vUnits.symbol}',
                )),
    );
  }
  vFlow
    ..gap(10)
    ..line(vT.weekNotes, pBold: true, pSize: 13);
  if (pReport.notes.isEmpty) {
    vFlow.line(vT.noNote);
  }
  for (final HouseNote vNote in pReport.notes) {
    vFlow.line(
      vT.dated('${_date(vNote.at)}${vNote.room == null ? '' : ' ${vNote.room}'}', vNote.text),
    );
  }

  return _assemble(vFlow.pages);
}

/// PDF du bilan d'une année : chauffage des mois chiffrables, dépenses de chantier par pièce, une
/// ligne par pièce (moyenne, extrêmes, humidité, mois le plus chaud et le plus froid), puis les notes.
Uint8List buildAnnualReportPdf(AnnualReport pReport, DateTime pNow, {Units? pUnits}) {
  final vUnits = pUnits ?? Units();
  final vT = _texts(vUnits);
  final vFlow = _TextFlow(vT.yearReport(pReport.year), vT.madeOn(_date(pNow)), pUnits: vUnits);
  final vHeating = pReport.heating;
  if (vHeating != null) {
    vFlow
      ..line(vT.heating, pBold: true, pSize: 13)
      ..line(
        [
          vT.aboutEuros(vT.number(vHeating.total)),
          if (vHeating.clim != null) vT.clims(vT.number(vHeating.clim!)),
          if (vHeating.stove != null) vT.stove(vT.number(vHeating.stove!)),
        ].join(', '),
      )
      ..line(vHeating.months == 12 ? vT.allMonths : vT.someMonths(vHeating.months, keptRunDays))
      ..gap(10);
  }
  if (pReport.expenses.isNotEmpty) {
    vFlow
      ..line(vT.siteExpenses, pBold: true, pSize: 13)
      ..line(
        vT.total(vT.money(pReport.expenses.fold<double>(0, (pSum, pItem) => pSum + pItem.amount))),
      );
    final vRooms = totalsByRoom(pReport.expenses);
    for (final vRoom in (vRooms.keys.toList()..sort())) {
      vFlow.line(vT.roomEuros(vRoom, vT.money(vRooms[vRoom]!)));
    }
    vFlow.gap(10);
  }
  vFlow.line(vT.rooms, pBold: true, pSize: 13);
  if (pReport.rooms.isEmpty) {
    vFlow.line(vT.noReadingYear);
  }
  for (final vRoom in pReport.rooms) {
    vFlow.line(
      vT.roomMean(
            vRoom.room,
            _temp(vUnits, vRoom.meanTemp),
            _tempNumber(vUnits, vRoom.minTemp),
            _tempNumber(vUnits, vRoom.maxTemp),
            vRoom.meanHumidity.round(),
          ) +
          vT.warmCold(vRoom.warmestMonth, vRoom.coldestMonth),
    );
  }
  vFlow
    ..gap(10)
    ..line(vT.yearNotes, pBold: true, pSize: 13);
  if (pReport.notes.isEmpty) {
    vFlow.line(vT.noNote);
  }
  for (final HouseNote vNote in pReport.notes) {
    vFlow.line(
      vT.dated('${_date(vNote.at)}${vNote.room == null ? '' : ' ${vNote.room}'}', vNote.text),
    );
  }

  return _assemble(vFlow.pages);
}

/// PDF du bilan des saisons de chauffe gardées : jours relevés, heures de clim et de poêle et coût
/// de chacune, de la plus ancienne à la plus récente, avec l'objectif de dépense s'il existe.
Uint8List buildSeasonReportPdf(SeasonData pData, DateTime pNow, {Units? pUnits}) {
  final vUnits = pUnits ?? Units();
  final vT = _texts(vUnits);
  final vFlow = _TextFlow(vT.seasons, vT.madeOn(_date(pNow)), pUnits: vUnits);
  if (pData.seasons.isEmpty) {
    vFlow.line(vT.noSeason);
  }
  final vKeys = pData.seasons.keys.toList()..sort();
  for (final vKey in vKeys) {
    final vSeason = pData.seasons[vKey]!;
    vFlow
      ..line('$vKey-${int.parse(vKey) + 1}', pBold: true, pSize: 13)
      ..line(
        vT.seasonLine(
          vSeason.days,
          vT.number(vSeason.climHours),
          vT.number(vSeason.stoveHours),
          vSeason.cost == null ? null : vT.number(vSeason.cost!),
        ),
      )
      ..gap(6);
  }
  if (pData.goal != null) {
    vFlow.line(vT.seasonGoal(vT.number(pData.goal!)));
  }

  return _assemble(vFlow.pages);
}

/// PDF du journal de chantier : une ligne par entrée, du plus ancien au plus récent. [pDryingLabel]
/// est le texte d'un début de suivi du séchage.
Uint8List buildSiteJournalPdf(
  List<SiteEntry> pEntries,
  DateTime pNow, {
  required String pDryingLabel,
  Units? pUnits,
}) {
  final vUnits = pUnits ?? Units();
  final vT = _texts(vUnits);
  final vFlow = _TextFlow(vT.siteJournal, vT.madeOn(_date(pNow)), pUnits: vUnits);
  if (pEntries.isEmpty) {
    vFlow.line(vT.noEntry);
  }
  for (final vEntry in pEntries) {
    vFlow.line(
      vT.dated(
        '${_date(vEntry.at)} ${vEntry.room ?? ''}'.trim(),
        vEntry.kind == SiteKind.drying ? pDryingLabel : vEntry.text,
      ),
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
  final vT = _texts(vUnits);
  final vFlow = _TextFlow(vT.roomTitle(pSheet.room), vT.madeOnSheet(_date(pNow)), pUnits: vUnits);
  if (pSheet.floor != null) {
    vFlow.line(vT.level(pSheet.floor!));
  }
  final vArea = pSheet.area;
  final vCeiling = pSheet.ceiling;
  vFlow.line(
    vArea == null && vCeiling == null
        ? vT.noSize
        : [
            if (vArea != null) vT.area(vT.number(vArea)),
            if (vCeiling != null) vT.ceiling(vT.number(vCeiling)),
            if (pSheet.volume != null) vT.volume(vT.number(pSheet.volume!)),
          ].join(', '),
  );
  vFlow.line(vT.sensors(pSheet.sensors.join(', ')));
  vFlow.gap(8);
  vFlow.line(vT.measures, pBold: true, pSize: 13);
  vFlow.line(
    pSheet.temp == null
        ? vT.noRecent
        : vT.now(_temp(vUnits, pSheet.temp!), pSheet.humidity!.round()),
  );
  if (pSheet.tempMin != null) {
    vFlow.line(
      vT.sheetRange(
        pSheet.days,
        _tempNumber(vUnits, pSheet.tempMin!),
        _temp(vUnits, pSheet.tempMax!),
        _temp(vUnits, pSheet.tempMean!),
        pSheet.readingCount,
      ),
    );
  }
  vFlow.gap(6);
  vFlow.curve(pDays);
  vFlow.gap(8);
  vFlow.line(vT.notes, pBold: true, pSize: 13);
  if (pSheet.notes.isEmpty) {
    vFlow.line(vT.noNote);
  }
  for (final vNote in pSheet.notes.reversed) {
    vFlow.line(vT.dated(_date(vNote.at), vNote.text));
  }
  if (pBudget.isNotEmpty || pPlanned != null) {
    vFlow.gap(8);
    vFlow.line(vT.siteBudget, pBold: true, pSize: 13);
    for (final vItem in pBudget) {
      vFlow.line(vT.budgetItem(_date(vItem.at), vItem.label, vT.money(vItem.amount)));
    }
    final vSpent = pBudget.fold<double>(0, (pSum, pItem) => pSum + pItem.amount);
    vFlow.line(vT.total(vT.money(vSpent)));
    if (pPlanned != null) {
      vFlow.line(
        vSpent <= pPlanned
            ? vT.budgetLeft(vT.money(pPlanned), vT.money(pPlanned - vSpent))
            : vT.budgetOver(vT.money(pPlanned), vT.money(vSpent - pPlanned)),
      );
    }
  }

  return _assemble(vFlow.pages);
}

String _date(DateTime pAt) =>
    '${pAt.day.toString().padLeft(2, '0')}/${pAt.month.toString().padLeft(2, '0')}/${pAt.year}';
