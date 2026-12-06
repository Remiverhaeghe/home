import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/command_history.dart';
import 'package:home/logic/units.dart';
import 'package:home/state/command_log.dart';
import 'package:home/storage/command_store.dart';
import 'package:home/ui/command_history_screen.dart';
import 'package:home/ui/units_scope.dart';

import '../support/localized.dart';

void main() {
  Future<CommandLog> logWith(List<CommandEntry> pHistory) async {
    final vLog = CommandLog(MemoryCommandStore(pHistory));
    await vLog.load();

    return vLog;
  }

  testWidgets('sans commande, l\'écran dit ce qui apparaîtra', (pTester) async {
    final vLog = await logWith([]);

    await pTester.pumpWidget(localized(CommandHistoryScreen(log: vLog)));
    await pTester.pumpAndSettle();

    expect(find.byKey(const Key('commands-empty')), findsOneWidget);
  });

  testWidgets('les commandes sont listées avec leur source et le nom des appareils', (
    pTester,
  ) async {
    final vLog = await logWith([
      CommandEntry(
        at: DateTime(2026, 11, 29, 9, 30),
        kind: CommandKind.ac,
        text: 'clim 192.168.x.20 : consigne 21,0 °C',
        source: CommandSource.plan,
      ),
      CommandEntry(
        at: DateTime(2026, 11, 28, 18),
        kind: CommandKind.relay,
        text: 'relais « Garage » : impulsion',
      ),
    ]);

    await pTester.pumpWidget(
      localized(CommandHistoryScreen(log: vLog, names: const {'192.168.x.20': 'Salon'})),
    );
    await pTester.pumpAndSettle();

    expect(find.text('clim Salon : consigne 21,0 °C'), findsOneWidget);
    expect(find.textContaining('plan de chauffe'), findsOneWidget);
    expect(find.text('relais « Garage » : impulsion'), findsOneWidget);
  });

  testWidgets('en °F, la consigne enregistrée en °C est réécrite', (pTester) async {
    final vLog = await logWith([
      CommandEntry(
        at: DateTime(2026, 11, 29, 9, 30),
        kind: CommandKind.ac,
        text: 'clim Salon : consigne 21,0 °C',
      ),
    ]);

    await pTester.pumpWidget(
      localized(
        UnitsScope(
          units: Units(temperature: TemperatureUnit.fahrenheit),
          child: CommandHistoryScreen(log: vLog),
        ),
      ),
    );
    await pTester.pumpAndSettle();

    expect(find.text('clim Salon : consigne 69,8 °F'), findsOneWidget);
  });

  testWidgets('un filtre ne garde qu\'une sorte, et le dit quand il n\'y en a pas', (
    pTester,
  ) async {
    final vLog = await logWith([
      CommandEntry(at: DateTime(2026, 11, 28), kind: CommandKind.relay, text: 'relais « Velux »'),
    ]);

    await pTester.pumpWidget(localized(CommandHistoryScreen(log: vLog)));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('command-kind-stove')));
    await pTester.pumpAndSettle();

    expect(find.text('relais « Velux »'), findsNothing);
    expect(find.text('Aucune commande de cette sorte.'), findsOneWidget);

    await pTester.tap(find.byKey(const Key('command-kind-relay')));
    await pTester.pumpAndSettle();

    expect(find.text('relais « Velux »'), findsOneWidget);
  });

  testWidgets('effacer demande confirmation, annuler garde tout, confirmer vide l\'historique', (
    pTester,
  ) async {
    final vStore = MemoryCommandStore([
      CommandEntry(at: DateTime(2026, 11, 29, 9), kind: CommandKind.stove, text: 'poêle : marche'),
    ]);
    final vLog = CommandLog(vStore);
    await vLog.load();
    await pTester.pumpWidget(localized(CommandHistoryScreen(log: vLog)));
    await pTester.pumpAndSettle();

    await pTester.tap(find.byKey(const Key('commands-clear')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('commands-clear-cancel')));
    await pTester.pumpAndSettle();
    expect(vLog.history, hasLength(1));

    await pTester.tap(find.byKey(const Key('commands-clear')));
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('commands-clear-confirm')));
    await pTester.pumpAndSettle();

    expect(vLog.history, isEmpty);
    expect(vStore.saved, isEmpty);
    expect(find.byKey(const Key('commands-empty')), findsOneWidget);
  });
}
