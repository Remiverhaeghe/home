import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/dashed_line.dart';

class _Recorder implements Canvas {
  final lines = <(Offset, Offset)>[];

  @override
  void drawLine(Offset pFrom, Offset pTo, Paint pPaint) => lines.add((pFrom, pTo));

  @override
  dynamic noSuchMethod(Invocation pInvocation) => null;
}

void main() {
  test('un segment de 30 px donne trois tirets de 6 px séparés de 4 px', () {
    final vCanvas = _Recorder();

    drawDashedLine(vCanvas, Offset.zero, const Offset(30, 0), Paint());

    expect(vCanvas.lines, hasLength(3));
    expect(vCanvas.lines.first, (Offset.zero, const Offset(6, 0)));
    expect(vCanvas.lines[1].$1, const Offset(10, 0));
  });

  test('le dernier tiret s\'arrête à la fin du segment', () {
    final vCanvas = _Recorder();

    drawDashedLine(vCanvas, Offset.zero, const Offset(12, 0), Paint());

    expect(vCanvas.lines, hasLength(2));
    expect(vCanvas.lines.last.$2, const Offset(12, 0));
  });

  test('un segment oblique garde sa direction', () {
    final vCanvas = _Recorder();

    drawDashedLine(vCanvas, Offset.zero, const Offset(30, 40), Paint(), pDash: 10, pSpace: 10);

    expect(vCanvas.lines.first.$2, const Offset(6, 8));
    expect(vCanvas.lines.last.$2.dx / vCanvas.lines.last.$2.dy, closeTo(0.75, 0.001));
  });

  test('un segment de longueur nulle ne trace rien', () {
    final vCanvas = _Recorder();

    drawDashedLine(vCanvas, const Offset(5, 5), const Offset(5, 5), Paint());

    expect(vCanvas.lines, isEmpty);
  });
}
