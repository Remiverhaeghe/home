import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/relay.dart';
import 'package:home/logic/relay_state.dart';

void main() {
  final vT0 = DateTime(2026, 12, 6, 8);
  const vTravel = Duration(seconds: 25);

  RelayPress press(RelayAction pAction, DateTime pAt) => RelayPress(action: pAction, at: pAt);

  RelayConfirmation confirmed(RelayPosition pPosition, [DateTime? pAt]) =>
      RelayConfirmation(position: pPosition, at: pAt ?? vT0);

  RelayEstimate run(
    List<RelayPress> pPresses, {
    RelayConfirmation? pConfirmed,
    DateTime? pNow,
  }) => estimateRelay(
    pPresses: pPresses,
    pConfirmed: pConfirmed,
    pNow: pNow ?? vT0.add(const Duration(hours: 1)),
    pTravel: vTravel,
  );

  group('estimateRelay', () {
    test('rien de confirmé et un appui qui alterne : position inconnue', () {
      final vEstimate = run([press(RelayAction.toggle, vT0.add(const Duration(minutes: 5)))]);

      expect(vEstimate.position, RelayPosition.unknown);
      expect(vEstimate.confidence, RelayConfidence.doubtful);
    });

    test('confirmé fermé, un appui : ouvert, estimé', () {
      final vAt = vT0.add(const Duration(minutes: 10));
      final vEstimate = run(
        [press(RelayAction.toggle, vAt)],
        pConfirmed: confirmed(RelayPosition.closed),
      );

      expect(vEstimate.position, RelayPosition.open);
      expect(vEstimate.confidence, RelayConfidence.estimated);
      expect(vEstimate.since, vAt);
      expect(vEstimate.moving, isFalse);
    });

    test('deux appuis espacés : de nouveau fermé', () {
      final vEstimate = run(
        [
          press(RelayAction.toggle, vT0.add(const Duration(minutes: 10))),
          press(RelayAction.toggle, vT0.add(const Duration(minutes: 20))),
        ],
        pConfirmed: confirmed(RelayPosition.closed),
      );

      expect(vEstimate.position, RelayPosition.closed);
    });

    test('un appui pendant la course arrête la porte : inconnue', () {
      final vEstimate = run(
        [
          press(RelayAction.toggle, vT0.add(const Duration(minutes: 10))),
          press(RelayAction.toggle, vT0.add(const Duration(minutes: 10, seconds: 10))),
        ],
        pConfirmed: confirmed(RelayPosition.closed),
      );

      expect(vEstimate.position, RelayPosition.unknown);
    });

    test('un ordre open ou close fixe la position même sans confirmation', () {
      expect(
        run([press(RelayAction.open, vT0.add(const Duration(minutes: 1)))]).position,
        RelayPosition.open,
      );
      expect(
        run([press(RelayAction.close, vT0.add(const Duration(minutes: 1)))]).position,
        RelayPosition.closed,
      );
    });

    test('stop efface la position', () {
      final vEstimate = run([
        press(RelayAction.open, vT0.add(const Duration(minutes: 1))),
        press(RelayAction.stop, vT0.add(const Duration(minutes: 2))),
      ]);

      expect(vEstimate.position, RelayPosition.unknown);
    });

    test('pendant la course : en mouvement', () {
      final vAt = vT0.add(const Duration(minutes: 10));
      final vEstimate = run(
        [press(RelayAction.toggle, vAt)],
        pConfirmed: confirmed(RelayPosition.closed),
        pNow: vAt.add(const Duration(seconds: 10)),
      );

      expect(vEstimate.position, RelayPosition.open);
      expect(vEstimate.moving, isTrue);
    });

    test('aucun ordre depuis la confirmation : confirmé', () {
      final vEstimate = run(const [], pConfirmed: confirmed(RelayPosition.closed));

      expect(vEstimate.position, RelayPosition.closed);
      expect(vEstimate.confidence, RelayConfidence.confirmed);
      expect(vEstimate.since, vT0);
    });

    test('les ordres plus anciens que la confirmation sont ignorés', () {
      final vEstimate = run(
        [press(RelayAction.toggle, vT0.subtract(const Duration(hours: 1)))],
        pConfirmed: confirmed(RelayPosition.closed),
      );

      expect(vEstimate.position, RelayPosition.closed);
      expect(vEstimate.confidence, RelayConfidence.confirmed);
    });

    test('trois ordres sans confirmation : douteux', () {
      final vEstimate = run(
        [
          press(RelayAction.toggle, vT0.add(const Duration(minutes: 10))),
          press(RelayAction.toggle, vT0.add(const Duration(minutes: 20))),
          press(RelayAction.toggle, vT0.add(const Duration(minutes: 30))),
        ],
        pConfirmed: confirmed(RelayPosition.closed),
      );

      expect(vEstimate.position, RelayPosition.open);
      expect(vEstimate.confidence, RelayConfidence.doubtful);
    });

    test('plus de vingt-quatre heures : douteux, même confirmé', () {
      final vOld = run(
        const [],
        pConfirmed: confirmed(RelayPosition.closed),
        pNow: vT0.add(const Duration(hours: 25)),
      );

      expect(vOld.position, RelayPosition.closed);
      expect(vOld.confidence, RelayConfidence.doubtful);
    });

    test('la durée de course dépend du genre', () {
      expect(relayTravel(RelayKind.garage), const Duration(seconds: 25));
      expect(relayTravel(RelayKind.velux), const Duration(seconds: 45));
      expect(relayTravel(RelayKind.other), const Duration(seconds: 10));
    });
  });

  group('RelayHistory', () {
    test('garde les vingt derniers ordres', () {
      var vHistory = const RelayHistory();
      for (var vIndex = 0; vIndex < 25; vIndex++) {
        vHistory = vHistory.withPress(
          press(RelayAction.toggle, vT0.add(Duration(minutes: vIndex))),
        );
      }

      expect(vHistory.presses, hasLength(relayKeepPresses));
      expect(vHistory.presses.first.at, vT0.add(const Duration(minutes: 5)));
    });

    test('une confirmation efface les ordres d’avant', () {
      final vHistory = const RelayHistory()
          .withPress(press(RelayAction.toggle, vT0))
          .withConfirmation(confirmed(RelayPosition.open));

      expect(vHistory.presses, isEmpty);
      expect(vHistory.confirmed!.position, RelayPosition.open);
    });
  });

  group('fichier relais-etat.json', () {
    test('aller et retour sans perte', () {
      final vHistories = {
        'a/shellyGen2/0': RelayHistory(
          confirmed: confirmed(RelayPosition.closed),
          presses: [press(RelayAction.toggle, vT0.add(const Duration(minutes: 5)))],
        ),
        'b/shellyGen1/1': const RelayHistory(),
      };

      final vBack = parseRelayState(relayStateJson(vHistories));

      expect(vBack.keys, ['a/shellyGen2/0', 'b/shellyGen1/1']);
      expect(vBack['a/shellyGen2/0']!.confirmed!.position, RelayPosition.closed);
      expect(vBack['a/shellyGen2/0']!.confirmed!.at, vT0);
      expect(vBack['a/shellyGen2/0']!.presses.single.action, RelayAction.toggle);
      expect(vBack['b/shellyGen1/1']!.confirmed, isNull);
      expect(vBack['b/shellyGen1/1']!.presses, isEmpty);
    });

    test('fichier abîmé, d’une autre version ou illisible : vide ou partiel', () {
      expect(parseRelayState('pas du json'), isEmpty);
      expect(parseRelayState('{"version": 2, "buttons": {}}'), isEmpty);
      expect(parseRelayState('{"version": 1, "buttons": []}'), isEmpty);
      final vPartial = parseRelayState(
        '{"version": 1, "buttons": {"x": 3, "y": {"confirmed": {"position": "ouvert", '
        '"at": "2026-12-06T08:00:00"}, "presses": [{"action": "toggle", "at": "n’importe quoi"}, '
        '{"action": "open", "at": "2026-12-06T09:00:00"}]}}}',
      );

      expect(vPartial.keys, ['y']);
      expect(vPartial['y']!.confirmed, isNull);
      expect(vPartial['y']!.presses.single.action, RelayAction.open);
    });
  });
}
