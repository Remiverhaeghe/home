import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/rooms.dart';
import 'package:home/ui/rooms_heatmap.dart';

import '../support/localized.dart';

RoomStatus _room(String pName, int pFloor, double pTemp) => RoomStatus(
  room: pName,
  floor: pFloor,
  sensors: [pName],
  temp: pTemp,
  humidity: 50,
  range: const HumidityRange(40, 60),
);

void main() {
  test('bleu sous 14 °C, ambre au-dessus de 26 °C, dégradé entre les deux', () {
    expect(heatColor(10), (red: 66, green: 133, blue: 244));
    expect(heatColor(30), (red: 255, green: 183, blue: 77));
    expect(heatColor(20).red, inInclusiveRange(66, 255));
  });

  testWidgets('une tuile par pièce, groupées par niveau', (pTester) async {
    await pTester.pumpWidget(
      localized(
        Scaffold(
          body: RoomsHeatMap(rooms: [_room('Salon', 0, 21), _room('Chambre', 1, 17)]),
        ),
      ),
    );

    expect(find.text('Carte thermique'), findsOneWidget);
    expect(find.byKey(const Key('heat-Salon')), findsOneWidget);
    expect(find.byKey(const Key('heat-Chambre')), findsOneWidget);
  });

  testWidgets('sans pièce, rien', (pTester) async {
    await pTester.pumpWidget(localized(const Scaffold(body: RoomsHeatMap(rooms: []))));

    expect(find.text('Carte thermique'), findsNothing);
  });
}
