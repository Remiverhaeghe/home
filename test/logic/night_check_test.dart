import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/night_check.dart';
import 'package:home/logic/relay.dart';
import 'package:home/logic/relay_state.dart';

void main() {
  const vGarage = RelayButton(name: 'Garage', host: '192.168.1.40', kind: RelayKind.garage);
  const vUp = RelayButton(
    name: 'Monter',
    host: '192.168.1.41',
    kind: RelayKind.velux,
    action: RelayAction.open,
    target: 'Velux salon',
  );
  const vDown = RelayButton(
    name: 'Descendre',
    host: '192.168.1.41',
    channel: 1,
    kind: RelayKind.velux,
    action: RelayAction.close,
    target: 'Velux salon',
  );
  const vLamp = RelayButton(name: 'Lampe', host: '192.168.1.42');

  RelayEstimate estimate(
    RelayPosition pPosition,
    RelayConfidence pConfidence, {
    bool pMoving = false,
  }) => RelayEstimate(position: pPosition, confidence: pConfidence, moving: pMoving);

  test('fermé et sûr : rien à vérifier', () {
    final vStatuses = openingStatuses([
      vGarage,
    ], (_) => estimate(RelayPosition.closed, RelayConfidence.confirmed));

    expect(vStatuses.single.state, OpeningState.closed);
    expect(toCheckBeforeNight(vStatuses), isEmpty);
  });

  test('fermé mais estimé : toujours accepté', () {
    final vStatuses = openingStatuses([
      vGarage,
    ], (_) => estimate(RelayPosition.closed, RelayConfidence.estimated));

    expect(vStatuses.single.state, OpeningState.closed);
  });

  test('ouvert : à signaler, ouvert', () {
    final vStatuses = openingStatuses([
      vGarage,
    ], (_) => estimate(RelayPosition.open, RelayConfidence.doubtful));

    expect(vStatuses.single.state, OpeningState.open);
    expect(toCheckBeforeNight(vStatuses).single.name, 'Garage');
  });

  test('fermé mais douteux, inconnu ou en mouvement : incertain', () {
    for (final vEstimate in [
      estimate(RelayPosition.closed, RelayConfidence.doubtful),
      const RelayEstimate.unknown(),
      estimate(RelayPosition.closed, RelayConfidence.estimated, pMoving: true),
    ]) {
      expect(openingStatuses([vGarage], (_) => vEstimate).single.state, OpeningState.unsure);
    }
  });

  test('deux boutons d’un même Velux ne font qu’une ouverture, nommée par la cible', () {
    final vStatuses = openingStatuses([
      vUp,
      vDown,
    ], (_) => estimate(RelayPosition.open, RelayConfidence.estimated));

    expect(vStatuses, hasLength(1));
    expect(vStatuses.single.name, 'Velux salon');
    expect(vStatuses.single.kind, RelayKind.velux);
  });

  test('un bouton d’un autre genre n’est pas une ouverture', () {
    expect(openingStatuses([vLamp], (_) => const RelayEstimate.unknown()), isEmpty);
  });
}
