import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/command_history.dart';
import 'package:home/logic/manual_hold.dart';

final _now = DateTime(2026, 12, 6, 12);

CommandEntry _entry(
  Duration pAgo,
  String pText, {
  CommandSource pSource = CommandSource.manual,
  CommandKind pKind = CommandKind.ac,
}) => CommandEntry(at: _now.subtract(pAgo), kind: pKind, text: pText, source: pSource);

void main() {
  test('une clim réglée à la main depuis moins de trois heures est mise de côté', () {
    final vHeld = manuallyHeldClims([
      _entry(const Duration(minutes: 5), 'clim Salon canapé : arrêt'),
      _entry(const Duration(hours: 2, minutes: 59), 'clim Chambre : consigne 21,0 °C'),
    ], _now);

    expect(vHeld, {'Salon canapé', 'Chambre'});
  });

  test('au bout de trois heures, le plan reprend la main', () {
    final vHeld = manuallyHeldClims([
      _entry(manualHold, 'clim Salon canapé : arrêt'),
    ], _now);

    expect(vHeld, isEmpty);
  });

  test('les commandes du plan, du poêle et du futur ne comptent pas', () {
    final vHeld = manuallyHeldClims([
      _entry(
        const Duration(minutes: 5),
        'clim Salon canapé : mode froid',
        pSource: CommandSource.plan,
      ),
      _entry(const Duration(minutes: 5), 'poêle : marche', pKind: CommandKind.stove),
      _entry(const Duration(minutes: -5), 'clim Salon canapé : arrêt'),
      _entry(const Duration(minutes: 5), 'clim sans réglage'),
    ], _now);

    expect(vHeld, isEmpty);
  });
}
