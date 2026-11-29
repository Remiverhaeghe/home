import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/native_action.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 18, 30);

  test('une action s\'écrit sur une ligne que le code natif sait écrire aussi', () {
    final vLine = nativeActionLine(NativeAction.away, vNow);

    expect(vLine, contains('"action":"away"'));
    expect(parseNativeActions(vLine), [NativeAction.away]);
    expect(nativeActionName(NativeAction.back), 'back');
  });

  test('les lignes abîmées ou inconnues sont ignorées, les autres gardent leur ordre', () {
    const vText =
        '{"action":"away","at":"2026-12-07T18:30:00"}\n'
        'pas du json\n'
        '{"action":"danser"}\n'
        '[1,2]\n'
        '\n'
        '{"action":"back"}\n';

    expect(parseNativeActions(vText), [NativeAction.away, NativeAction.back]);
  });

  test('seule la dernière demande compte', () {
    expect(lastNativeAction([]), isNull);
    expect(lastNativeAction([NativeAction.away, NativeAction.back]), NativeAction.back);
  });

  test('une absence lancée d\'un geste dure jusqu\'au lendemain 18 h', () {
    final vAway = awayVacation(vNow);

    expect(vAway.from, vNow);
    expect(vAway.until, DateTime(2026, 12, 8, 18));
    expect(vAway.preheat, awayPreheat);
    expect(vAway.isActiveAt(DateTime(2026, 12, 8, 12)), isTrue);
    expect(vAway.isActiveAt(DateTime(2026, 12, 8, 18)), isFalse);
  });

  test('en fin de mois, le lendemain passe bien au mois suivant', () {
    expect(awayVacation(DateTime(2026, 12, 31, 9)).until, DateTime(2027, 1, 1, 18));
  });
}
