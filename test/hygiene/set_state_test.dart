import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `setState(() => _x = charge())` rend le résultat de l'affectation : si `charge()` renvoie un
/// Future, Flutter lève « setState() callback argument returned a Future ». Le travail asynchrone se
/// fait avant, et le rappel affecte dans un bloc.
void main() {
  test('aucun setState ne reçoit un rappel asynchrone ou une affectation de Future', () {
    final vAsync = RegExp(r'setState\(\s*\(\)\s*async');
    final vAssign = RegExp(
      r'setState\(\s*\(\)\s*=>\s*[\w.]+\s*=\s*[^;{}]*\b(load|entries|read|fetch|refresh|find|get)\w*\(',
      caseSensitive: false,
    );
    final vBad = <String>[];
    for (final vEntity in Directory('lib').listSync(recursive: true)) {
      if (vEntity is! File || !vEntity.path.endsWith('.dart') || vEntity.path.contains('/gen/')) {
        continue;
      }
      final vText = vEntity.readAsStringSync();
      if (vAsync.hasMatch(vText) || vAssign.hasMatch(vText)) {
        vBad.add(vEntity.path);
      }
    }

    expect(vBad, isEmpty, reason: 'écrire setState(() { _x = ...; }) avec un bloc');
  });
}
