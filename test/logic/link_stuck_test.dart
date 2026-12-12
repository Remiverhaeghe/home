import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/link_stuck.dart';

void main() {
  test('un tour sans réponse ni état de connexion est bloqué', () {
    expect(tourLooksStuck(pExpected: 4, pMissed: 4, pConnectionEvents: 0), isTrue);
  });

  test('un tour qui a remonté des états de connexion n\'est pas bloqué', () {
    expect(tourLooksStuck(pExpected: 4, pMissed: 4, pConnectionEvents: 3), isFalse);
  });

  test('un tour où un capteur a répondu n\'est pas bloqué', () {
    expect(tourLooksStuck(pExpected: 4, pMissed: 3, pConnectionEvents: 0), isFalse);
  });

  test('sans capteur suivi, rien n\'est bloqué', () {
    expect(tourLooksStuck(pExpected: 0, pMissed: 0, pConnectionEvents: 0), isFalse);
  });

  test('seuls les états remontés par le Bluetooth comptent comme des états de connexion', () {
    expect(isConnectionEvent('connexion : connecting'), isTrue);
    expect(isConnectionEvent('connexion : connected'), isTrue);
    expect(isConnectionEvent('connexion en erreur : TimeoutException'), isTrue);
    expect(isConnectionEvent('connexion lancée'), isFalse);
    expect(isConnectionEvent('services : 4'), isFalse);
  });

  test('la remise à zéro attend deux tours de suite', () {
    expect(stuckRoundsBeforeReset, 2);
  });
}
