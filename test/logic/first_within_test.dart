import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/first_within.dart';

void main() {
  late StreamController<int> vSource;
  var vCancelled = false;

  setUp(() {
    vCancelled = false;
    vSource = StreamController<int>(onCancel: () => vCancelled = true);
  });

  test('la première valeur arrive, l\'écoute est fermée', () async {
    final vResult = firstWithin(vSource.stream, const Duration(seconds: 5));
    vSource
      ..add(7)
      ..add(8);

    expect(await vResult, 7);
    expect(vCancelled, isTrue);
  });

  test('délai dépassé : TimeoutException et écoute fermée', () async {
    await expectLater(
      firstWithin(vSource.stream, const Duration(milliseconds: 20)),
      throwsA(isA<TimeoutException>()),
    );

    expect(vCancelled, isTrue);
  });

  test('erreur du flux : transmise, écoute fermée', () async {
    final vResult = firstWithin(vSource.stream, const Duration(seconds: 5));
    vSource.addError(StateError('liaison coupée'));

    await expectLater(vResult, throwsA(isA<StateError>()));
    expect(vCancelled, isTrue);
  });

  test('flux terminé sans valeur : erreur claire', () async {
    final vResult = firstWithin(vSource.stream, const Duration(seconds: 5));
    await vSource.close();

    await expectLater(vResult, throwsA(isA<StateError>()));
  });

  test('l\'ancienne forme laissait l\'écoute ouverte (ce que le correctif évite)', () async {
    await expectLater(
      vSource.stream.first.timeout(const Duration(milliseconds: 20)),
      throwsA(isA<TimeoutException>()),
    );

    expect(vCancelled, isFalse);
  });

  group('collectWithin', () {
    test('rassemble jusqu\'au maximum puis ferme', () async {
      final vResult = collectWithin(vSource.stream, const Duration(seconds: 5), pMax: 2);
      vSource
        ..add(1)
        ..add(2)
        ..add(3);

      expect(await vResult, [1, 2]);
      expect(vCancelled, isTrue);
    });

    test('limite de temps totale, même sans aucune valeur', () async {
      final vValues = await collectWithin(vSource.stream, const Duration(milliseconds: 20));

      expect(vValues, isEmpty);
      expect(vCancelled, isTrue);
    });

    test('limite de temps totale malgré des valeurs qui continuent d\'arriver', () async {
      final vTicks = Stream<int>.periodic(const Duration(milliseconds: 5), (pN) => pN);
      final vValues = await collectWithin(vTicks, const Duration(milliseconds: 60));

      expect(vValues, isNotEmpty);
      expect(vValues.length, lessThan(20));
    });

    test('fin du flux ou erreur : ce qui est arrivé est gardé', () async {
      final vResult = collectWithin(vSource.stream, const Duration(seconds: 5));
      vSource.add(4);
      await vSource.close();
      expect(await vResult, [4]);

      final vFailing = StreamController<int>();
      final vAfterError = collectWithin(vFailing.stream, const Duration(seconds: 5));
      vFailing
        ..add(9)
        ..addError(StateError('Bluetooth coupé'));
      expect(await vAfterError, [9]);
      await vFailing.close();
    });
  });
}
