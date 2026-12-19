import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/ui/key_tiles.dart';

List<KeyTile> _tiles(int pCount) => [
  for (var vIndex = 0; vIndex < pCount; vIndex++)
    KeyTile(
      icon: Icons.thermostat,
      label: 'Tuile $vIndex',
      value: '$vIndex',
      valueKey: Key('v$vIndex'),
    ),
];

Future<void> _show(WidgetTester pTester, int pCount, double pWidth) async {
  await pTester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: pWidth,
            child: KeyTileGrid(tiles: _tiles(pCount)),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('trois tuiles tiennent sur une seule rangée, même sur un téléphone', (pTester) async {
    await _show(pTester, 3, 340);

    final vTops = [
      for (var vIndex = 0; vIndex < 3; vIndex++) pTester.getTopLeft(find.byKey(Key('v$vIndex'))).dy,
    ];
    expect(vTops.toSet().length, 1);
  });

  testWidgets('quatre tuiles restent sur deux colonnes sur un téléphone', (pTester) async {
    await _show(pTester, 4, 340);

    expect(
      pTester.getTopLeft(find.byKey(const Key('v0'))).dy,
      pTester.getTopLeft(find.byKey(const Key('v1'))).dy,
    );
    expect(
      pTester.getTopLeft(find.byKey(const Key('v2'))).dy,
      greaterThan(pTester.getTopLeft(find.byKey(const Key('v0'))).dy),
    );
  });

  testWidgets('trois tuiles sur une colonne étroite passent sur deux colonnes', (pTester) async {
    await _show(pTester, 3, 250);

    expect(
      pTester.getTopLeft(find.byKey(const Key('v2'))).dy,
      greaterThan(pTester.getTopLeft(find.byKey(const Key('v0'))).dy),
    );
  });
}
