
void zoomTests() {
  final vFrom = DateTime(2026, 12, 1);
  final vTo = DateTime(2026, 12, 8);

  test('un pincement qui écarte les doigts rapproche la fenêtre autour du point visé', () {
    final vWindow = zoomWindow(
      pFullFrom: vFrom,
      pFullTo: vTo,
      pBaseFrom: vFrom,
      pBaseTo: vTo,
      pScale: 2,
      pStartFocus: 0.5,
      pFocus: 0.5,
    );

    expect(vWindow.to.difference(vWindow.from), const Duration(hours: 84));
    expect(vWindow.from, DateTime(2026, 12, 2, 12));
  });

  test('la fenêtre reste dans les relevés et ne descend pas sous la durée minimale', () {
    final vLeft = zoomWindow(
      pFullFrom: vFrom,
      pFullTo: vTo,
      pBaseFrom: vFrom,
      pBaseTo: vTo,
      pScale: 4,
      pStartFocus: 0,
      pFocus: 0.9,
    );

    expect(vLeft.from, vFrom);

    final vTiny = zoomWindow(
      pFullFrom: vFrom,
      pFullTo: vTo,
      pBaseFrom: vFrom,
      pBaseTo: vTo,
      pScale: 100000,
      pStartFocus: 0.5,
      pFocus: 0.5,
    );

    expect(vTiny.to.difference(vTiny.from), const Duration(minutes: 30));

    final vOut = zoomWindow(
      pFullFrom: vFrom,
      pFullTo: vTo,
      pBaseFrom: DateTime(2026, 12, 3),
      pBaseTo: DateTime(2026, 12, 5),
      pScale: 0.01,
      pStartFocus: 0.5,
      pFocus: 0.5,
    );

    expect((from: vOut.from, to: vOut.to), (from: vFrom, to: vTo));
  });
}
