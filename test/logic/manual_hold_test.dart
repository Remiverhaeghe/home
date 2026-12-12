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

  test('une clim changée hors de l\'appli est aussi mise de côté', () {
    final vHeld = manuallyHeldClims([
      _entry(
        const Duration(minutes: 5),
        'clim Salle de bain : marche, consigne 28,0 °C',
        pSource: CommandSource.external,
      ),
    ], _now);

    expect(vHeld, {'Salle de bain'});
  });

  test('au bout de trois heures, le plan reprend la main', () {
    final vHeld = manuallyHeldClims([_entry(manualHold, 'clim Salon canapé : arrêt')], _now);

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

  test('la fin de la pause est trois heures après le dernier réglage manuel de cette clim', () {
    final vUntil = manualHoldUntil(
      [
        _entry(const Duration(hours: 2), 'clim Salon canapé : arrêt'),
        _entry(const Duration(minutes: 30), 'clim Salon canapé : consigne 21,0 °C'),
        _entry(const Duration(minutes: 10), 'clim Chambre : arrêt'),
      ],
      'Salon canapé',
      _now,
    );

    expect(vUntil, _now.subtract(const Duration(minutes: 30)).add(manualHold));
  });

  test('pas de pause pour une autre clim, une commande du plan ou un réglage trop ancien', () {
    final vHistory = [
      _entry(const Duration(minutes: 5), 'clim Chambre : arrêt'),
      _entry(const Duration(minutes: 5), 'clim Salon canapé : arrêt', pSource: CommandSource.plan),
      _entry(manualHold, 'clim Salon canapé : arrêt'),
    ];

    expect(manualHoldUntil(vHistory, 'Salon canapé', _now), isNull);
  });

  group('clim réglée hors de l\'appli', () {
    test('la pause court trois heures après un changement extérieur', () {
      final vUntil = externalHoldUntil(
        [
          _entry(
            const Duration(hours: 1),
            'clim 192.168.x.20 : arrêt',
            pSource: CommandSource.external,
          ),
        ],
        'clim 192.168.x.20',
        _now,
      );

      expect(vUntil, _now.add(const Duration(hours: 2)));
    });

    test('un geste de l\'appli, une autre clim ou une pause finie ne comptent pas', () {
      final vUntil = externalHoldUntil(
        [
          _entry(const Duration(hours: 1), 'clim 192.168.x.20 : arrêt'),
          _entry(
            const Duration(hours: 1),
            'clim 192.168.x.21 : arrêt',
            pSource: CommandSource.external,
          ),
          _entry(manualHold, 'clim 192.168.x.20 : marche', pSource: CommandSource.external),
        ],
        'clim 192.168.x.20',
        _now,
      );

      expect(vUntil, isNull);
    });
  });
}
