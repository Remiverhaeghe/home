import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/command_history.dart';
import 'package:home/logic/last_decision.dart';

CommandEntry _entry(int pHour, String pText, {CommandSource pSource = CommandSource.plan}) =>
    CommandEntry(
      at: DateTime(2026, 12, 11, pHour),
      kind: CommandKind.ac,
      text: pText,
      source: pSource,
    );

void main() {
  test('la décision la plus récente du plan pour la clim est renvoyée', () {
    final vHistory = [
      _entry(8, 'clim Salon : marche (plan : confort, pièce à 19,4 °C)'),
      _entry(6, 'clim Salon : arrêt (plan : confort, pièce à 21,5 °C)'),
      _entry(7, 'clim Chambre : marche'),
    ];

    final vLast = lastPlanDecision(vHistory, {'Salon'});

    expect(vLast!.at, DateTime(2026, 12, 11, 8));
    expect(vLast.text, 'marche (plan : confort, pièce à 19,4 °C)');
  });

  test('les réglages manuels et les autres clims sont ignorés', () {
    final vHistory = [
      _entry(9, 'clim Salon : consigne 22 °C', pSource: CommandSource.manual),
      _entry(7, 'clim Chambre : marche'),
    ];

    expect(lastPlanDecision(vHistory, {'Salon'}), isNull);
  });

  test('une clim du réseau se retrouve par son adresse masquée', () {
    final vHistory = [_entry(5, 'clim 192.168.x.20 : marche (plan : confort)')];

    expect(lastPlanDecision(vHistory, {'Salon', '192.168.x.20'})!.text, 'marche (plan : confort)');
  });
}
