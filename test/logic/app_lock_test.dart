import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/app_lock.dart';

void main() {
  test('un code a de quatre à huit chiffres, rien d\'autre', () {
    expect(isValidPin('1234'), isTrue);
    expect(isValidPin('12345678'), isTrue);
    expect(isValidPin('123'), isFalse);
    expect(isValidPin('123456789'), isFalse);
    expect(isValidPin('12a4'), isFalse);
    expect(isValidPin(''), isFalse);
    expect(isValidPin('1234\n'), isFalse);
  });

  test('l\'empreinte dépend du code et du sel, et ne contient pas le code', () {
    final vHash = hashPin('1234', 'sel');

    expect(hashPin('1234', 'sel'), vHash);
    expect(hashPin('1235', 'sel'), isNot(vHash));
    expect(hashPin('1234', 'autre'), isNot(vHash));
    expect(vHash, isNot(contains('1234')));
  });

  test('le sel change d\'un tirage à l\'autre', () {
    final vRandom = Random(1);

    expect(newSalt(vRandom), isNot(newSalt(vRandom)));
  });

  test('l\'attente démarre au quatrième essai raté, double, puis plafonne', () {
    expect(lockoutAfter(0), Duration.zero);
    expect(lockoutAfter(2), Duration.zero);
    expect(lockoutAfter(3), const Duration(seconds: 30));
    expect(lockoutAfter(4), const Duration(seconds: 60));
    expect(lockoutAfter(5), const Duration(seconds: 120));
    expect(lockoutAfter(40), maxLockout);
  });

  test('le bon code est reconnu, un autre non', () {
    final vData = LockData(salt: 's', hash: hashPin('4321', 's'));

    expect(vData.matches('4321'), isTrue);
    expect(vData.matches('4322'), isFalse);
    expect(vData.matches(''), isFalse);
  });

  test('le fichier du verrou se relit, avec les échecs et l\'attente', () {
    final vUntil = DateTime(2026, 11, 29, 12);
    final vData = LockData(salt: 's', hash: 'h', failures: 4, lockedUntil: vUntil);

    final vBack = parseLock(lockJson(vData))!;

    expect((vBack.salt, vBack.hash, vBack.failures, vBack.lockedUntil), ('s', 'h', 4, vUntil));
    expect(parseLock(lockJson(const LockData(salt: 's', hash: 'h')))!.lockedUntil, isNull);
  });

  test('un fichier abîmé laisse l\'appli sans code', () {
    expect(parseLock('pas du json'), isNull);
    expect(parseLock('[]'), isNull);
    expect(parseLock('{"sel": "", "empreinte": "h"}'), isNull);
    expect(parseLock('{"sel": "s"}'), isNull);
    expect(parseLock('{"sel": "s", "empreinte": "h", "echecs": -2}')!.failures, 0);
  });
}
