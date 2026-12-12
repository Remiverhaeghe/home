import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/fire_and_log.dart';

void main() {
  tearDown(() => onFireFailure = null);

  test('un échec est noté avec son contexte', () async {
    final vSeen = <String>[];
    onFireFailure = (pContext, pError, pStack) => vSeen.add('$pContext : $pError');

    fireAndLog('plan', Future<void>.error(StateError('boum')));
    await Future<void>.delayed(Duration.zero);

    expect(vSeen, ['plan : Bad state: boum']);
  });

  test('une tâche réussie ne note rien', () async {
    final vSeen = <String>[];
    onFireFailure = (pContext, pError, pStack) => vSeen.add(pContext);

    fireAndLog('plan', Future<void>.value());
    await Future<void>.delayed(Duration.zero);

    expect(vSeen, isEmpty);
  });

  test('sans branchement, ou si le journal échoue, rien ne remonte', () async {
    fireAndLog('plan', Future<void>.error(StateError('boum')));
    onFireFailure = (pContext, pError, pStack) => throw StateError('journal');
    fireAndLog('plan', Future<void>.error(StateError('boum')));
    await Future<void>.delayed(Duration.zero);
  });
}
