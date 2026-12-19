import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/l10n/gen/app_localizations.dart';
import 'package:home/logic/room_day_dial.dart';
import 'package:home/ui/rooms_day_strip.dart';

Widget _app(Widget pChild) => MaterialApp(
  locale: const Locale('fr'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: pChild),
);

void main() {
  testWidgets('une ligne par pièce qui a des relevés', (pTester) async {
    final vHours = List<double?>.filled(24, null)
      ..[8] = 18
      ..[9] = 21;
    await pTester.pumpWidget(
      _app(
        RoomsDayStrip(
          days: [
            (room: 'Salon', dial: DayDial(hours: vHours, currentHour: 9)),
            (room: 'Cave', dial: DayDial(hours: List<double?>.filled(24, null), currentHour: 9)),
          ],
        ),
      ),
    );

    expect(find.byKey(const Key('rooms-day-strip')), findsOneWidget);
    expect(find.text('Salon'), findsOneWidget);
    expect(find.text('Cave'), findsNothing);
    // Le plus bas et le plus haut de la journée se lisent au bout de la ligne
    expect(find.text('18,0–21,0 °C'), findsOneWidget);
    // La légende dessine chaque repère avec son mot
    expect(find.text('Froid → chaud'), findsOneWidget);
    expect(find.text('Pas de relevé'), findsOneWidget);
    expect(find.text('Maintenant'), findsOneWidget);
  });

  testWidgets('chaque case a une hauteur : la bande se voit', (pTester) async {
    final vHours = List<double?>.filled(24, null)
      ..[8] = 18
      ..[9] = 21;
    await pTester.pumpWidget(
      _app(
        RoomsDayStrip(
          days: [(room: 'Salon', dial: DayDial(hours: vHours, currentHour: 9))],
        ),
      ),
    );

    final vFilled = pTester.getSize(find.byKey(const Key('day-cell-Salon-8')));
    final vEmpty = pTester.getSize(find.byKey(const Key('day-cell-Salon-3')));
    expect(vFilled.height, 18);
    expect(vFilled.width, greaterThan(4));
    expect(vEmpty.height, 18);
  });

  testWidgets('rien sans aucun relevé', (pTester) async {
    await pTester.pumpWidget(_app(const RoomsDayStrip(days: [])));

    expect(find.byKey(const Key('rooms-day-strip')), findsNothing);
  });
}
