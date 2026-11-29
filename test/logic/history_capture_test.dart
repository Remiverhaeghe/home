import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/history_capture.dart';
import 'package:home/logic/tp357.dart';

/// Une trame de la période « 7 jours » : opération a6, position, drapeau, puis [pRecords] relevés.
List<int> _frame(int pIndex, int pRecords) => [
  0xA6,
  pIndex & 0xFF,
  pIndex >> 8,
  0x00,
  for (var vRecord = 0; vRecord < pRecords; vRecord++) ...[0xC8, 0x00, 0x32],
];

void main() {
  test('sans trame, le journal le dit', () {
    final vLines = historyCaptureNotes(const [], HistoryPeriod.week, const Duration(seconds: 3));

    expect(vLines.single, contains('aucune trame reçue en 3.0 s'));
  });

  test('le résumé compte les trames, les relevés et l\'étendue des en-têtes', () {
    final vFrames = [for (var vIndex = 0; vIndex < 3; vIndex++) _frame(vIndex * 5, 5)];

    final vLines = historyCaptureNotes(vFrames, HistoryPeriod.week, const Duration(seconds: 2));

    expect(vLines.first, contains('3 trame(s), 15 relevé(s) décodé(s)'));
    expect(vLines.first, contains('en-tête de 0 à 10'));
    expect(vLines, hasLength(4));
    expect(vLines[1], contains('trame 1 : a6 00 00 00 c8 00 32'));
  });

  test('seules les premières et dernières trames sont recopiées en entier', () {
    final vFrames = [for (var vIndex = 0; vIndex < 100; vIndex++) _frame(vIndex, 1)];

    final vLines = historyCaptureNotes(vFrames, HistoryPeriod.week, const Duration(seconds: 9));

    expect(vLines, hasLength(1 + captureHead + captureTail));
    expect(vLines.last, contains('trame 100'));
    expect(vLines.any((pLine) => pLine.contains('trame 50 ')), isFalse);
  });

  test('l\'en-tête sur deux octets est lu petit-boutiste', () {
    final vLines = historyCaptureNotes([_frame(0x0102, 1)], HistoryPeriod.week, Duration.zero);

    expect(vLines.first, contains('en-tête de 258 à 258'));
  });
}
