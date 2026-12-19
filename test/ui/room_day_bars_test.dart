import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/l10n/gen/app_localizations.dart';
import 'package:home/logic/room_day_dial.dart';
import 'package:home/ui/room_day_bars.dart';
import 'package:home/ui/theme.dart';

Widget _app(Widget pChild) => MaterialApp(
  theme: buildTheme(),
  locale: const Locale('fr'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: pChild),
);

DayDial _dial() {
  final vHours = List<double?>.filled(24, null)
    ..[6] = 16.5
    ..[15] = 21
    ..[16] = 19;

  return DayDial(hours: vHours, currentHour: 16);
}

void main() {
  testWidgets('le plus bas et le plus haut sont écrits avec leur heure', (pTester) async {
    await pTester.pumpWidget(_app(RoomDayBars(dial: _dial())));

    expect(find.byKey(const Key('room-day-bars')), findsOneWidget);
    expect(find.text('16,5 °C · 6 h'), findsOneWidget);
    expect(find.text('21,0 °C · 15 h'), findsOneWidget);
    // Les heures de la règle, de six en six
    expect(find.text('00'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    // Sans repères, ni jour ni heures creuses
    expect(find.byKey(const Key('day-sun')), findsNothing);
    expect(find.byKey(const Key('day-cheap')), findsNothing);
  });

  testWidgets('le jour et les heures creuses sont deux liserés avec leur icône', (pTester) async {
    final vMarks = DialMarks(
      cheap: [for (var vHour = 0; vHour < 24; vHour++) vHour < 6],
      sunrise: 8.5,
      sunset: 17,
    );
    await pTester.pumpWidget(_app(RoomDayBars(dial: _dial(), marks: vMarks)));

    expect(find.byKey(const Key('day-sun')), findsOneWidget);
    expect(find.byKey(const Key('day-cheap')), findsOneWidget);
    expect(find.byIcon(Icons.wb_sunny_outlined), findsOneWidget);
    expect(find.byIcon(Icons.bolt), findsOneWidget);
  });

  testWidgets('sans relevé, un message au lieu des barres', (pTester) async {
    await pTester.pumpWidget(
      _app(RoomDayBars(dial: DayDial(hours: List<double?>.filled(24, null), currentHour: 3))),
    );

    expect(find.text('Pas de relevé sur les 24 dernières heures'), findsOneWidget);
    expect(find.byKey(const Key('day-lowest')), findsNothing);
  });

  test('la hauteur d\'une barre suit la température', () {
    expect(RoomDayBars.barHeight(16, 16, 20), RoomDayBars.barMin);
    expect(RoomDayBars.barHeight(20, 16, 20), RoomDayBars.barsHeight);
    expect(
      RoomDayBars.barHeight(18, 16, 20),
      (RoomDayBars.barMin + RoomDayBars.barsHeight) / 2,
    );
    // Une température qui n'a pas bougé : barres de mi-hauteur
    expect(
      RoomDayBars.barHeight(18, 18, 18),
      (RoomDayBars.barMin + RoomDayBars.barsHeight) / 2,
    );
    expect(RoomDayBars.barHeight(null, 16, 20), 3);
  });
}
