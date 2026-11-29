import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/absence_check.dart';
import 'package:home/logic/vacation.dart';

void main() {
  final vNow = DateTime(2026, 12, 1, 12);
  VacationMode vacation(DateTime pFrom, int pDays) => VacationMode(
    from: pFrom,
    until: pFrom.add(Duration(days: pDays)),
  );

  test('une absence lointaine et courte ne demande rien', () {
    expect(absenceWarnings(vacation(DateTime(2026, 12, 18), 10), vNow, pStoveOn: false), isEmpty);
  });

  test('une absence déjà commencée est signalée', () {
    expect(absenceWarnings(vacation(DateTime(2026, 12, 1), 3), vNow, pStoveOn: false), [
      AbsenceWarning.startsNow,
    ]);
  });

  test('plus de deux semaines est long, deux semaines pile non', () {
    expect(absenceWarnings(vacation(DateTime(2026, 12, 18), 14), vNow, pStoveOn: false), isEmpty);
    expect(absenceWarnings(vacation(DateTime(2026, 12, 18), 15), vNow, pStoveOn: false), [
      AbsenceWarning.long,
    ]);
  });

  test('le poêle allumé est rappelé, avec les autres points dans l\'ordre', () {
    expect(absenceWarnings(vacation(DateTime(2026, 12, 1), 20), vNow, pStoveOn: true), [
      AbsenceWarning.startsNow,
      AbsenceWarning.long,
      AbsenceWarning.stoveOn,
    ]);
  });
}
