import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/command_history.dart';

void main() {
  CommandEntry entry(int pDay, {CommandKind pKind = CommandKind.ac, String pText = 'clim'}) =>
      CommandEntry(at: DateTime(2026, 11, pDay), kind: pKind, text: pText);

  test('une commande ajoutée passe en tête', () {
    final vHistory = addCommand([entry(1)], entry(2, pText: 'poêle'));

    expect(vHistory.map((pEntry) => pEntry.text), ['poêle', 'clim']);
  });

  test('l\'historique garde au plus le nombre de commandes prévu', () {
    var vHistory = <CommandEntry>[];
    for (var vIndex = 0; vIndex < commandHistoryMax + 5; vIndex++) {
      vHistory = addCommand(vHistory, entry(1, pText: 'n$vIndex'));
    }

    expect(vHistory, hasLength(commandHistoryMax));
    expect(vHistory.first.text, 'n${commandHistoryMax + 4}');
  });

  test('le filtre garde une sorte, ou tout', () {
    final vHistory = [
      entry(3, pKind: CommandKind.relay),
      entry(2, pKind: CommandKind.stove),
      entry(1),
    ];

    expect(commandsOfKind(vHistory, null), hasLength(3));
    expect(commandsOfKind(vHistory, CommandKind.stove).single.kind, CommandKind.stove);
    expect(commandsOfKind(vHistory, CommandKind.ac).single.at, DateTime(2026, 11, 1));
  });

  test('le fichier garde la source, du plus récent au plus ancien', () {
    final vBack = parseCommandHistory(
      commandHistoryJson([
        entry(1),
        CommandEntry(
          at: DateTime(2026, 11, 5),
          kind: CommandKind.ac,
          text: 'clim 192.168.x.20 : consigne 21 °C',
          source: CommandSource.plan,
        ),
      ]),
    );

    expect(vBack.first.source, CommandSource.plan);
    expect(vBack.first.text, contains('consigne 21'));
    expect(vBack.last.source, CommandSource.manual);
  });

  test('une entrée abîmée est ignorée, un fichier illisible donne un historique vide', () {
    final vPartial = parseCommandHistory(
      '{"version":1,"commands":[{"at":"2026-11-01T00:00:00.000","kind":"relay","text":"ok"},'
      '{"at":"pas une date","kind":"ac","text":"x"},{"at":"2026-11-02","kind":"inconnu","text":"x"},'
      '{"at":"2026-11-02","kind":"ac","text":" "},5]}',
    );

    expect(vPartial.single.text, 'ok');
    expect(vPartial.single.source, CommandSource.manual);
    expect(parseCommandHistory('pas du json'), isEmpty);
    expect(parseCommandHistory('{"version":2,"commands":[]}'), isEmpty);
  });
}
