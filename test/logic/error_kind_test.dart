import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/error_kind.dart';

void main() {
  test('un type d\'erreur reste son seul nom', () {
    expect(errorKind(StateError('http://serveur/jeton=abc')), 'StateError');
    expect(errorKind(TimeoutException('trop long')), 'TimeoutException');
  });

  test('l\'Exception simple d\'une bibliothèque dit ce qui ne va pas', () {
    expect(
      errorKind(Exception('Bluetooth must be turned on')),
      '_Exception, Bluetooth must be turned on',
    );
  });

  test('une Exception dont le texte pourrait porter une adresse ou un jeton reste muette', () {
    expect(errorKind(Exception('échec sur https://api.exemple/x')), '_Exception');
    expect(errorKind(Exception('jeton=abc')), '_Exception');
    expect(errorKind(Exception('a' * 61)), '_Exception');
    expect(errorKind(Exception('')), '_Exception');
  });
}
