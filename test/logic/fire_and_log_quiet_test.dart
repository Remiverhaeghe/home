import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/fire_and_log.dart';

void main() {
  setUp(resetQuietFailures);
  tearDown(() => onFireFailure = null);

  test('une erreur rattrapée part au journal, une fois par heure et par endroit', () {
    final vNoted = <String>[];
    onFireFailure = (pContext, pError, _) => vNoted.add('$pContext : $pError');
    var vNow = DateTime(2026, 12, 17, 10);

    noteQuietFailure('relève', 'Bluetooth coupé', StackTrace.empty, pClock: () => vNow);
    noteQuietFailure('relève', 'Bluetooth coupé', StackTrace.empty, pClock: () => vNow);
    noteQuietFailure('devis', 'fichier illisible', StackTrace.empty, pClock: () => vNow);
    vNow = vNow.add(quietFailureGap);
    noteQuietFailure('relève', 'encore', StackTrace.empty, pClock: () => vNow);

    expect(vNoted, ['relève : Bluetooth coupé', 'devis : fichier illisible', 'relève : encore']);
  });

  test('sans journal branché ou avec un journal qui casse, rien ne lève', () {
    noteQuietFailure('sans journal', 'x', StackTrace.empty);
    onFireFailure = (_, _, _) => throw StateError('journal cassé');

    expect(() => noteQuietFailure('journal cassé', 'x', StackTrace.empty), returnsNormally);
  });
}
