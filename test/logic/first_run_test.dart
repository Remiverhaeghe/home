import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/demo.dart';
import 'package:home/logic/first_run.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 9);

  test('seuls les rappels avec une périodicité sont créés, à partir d\'aujourd\'hui', () {
    final vReminders = remindersFromChoices({
      maintenanceSuggestions[0]: 90,
      maintenanceSuggestions[1]: 0,
      maintenanceSuggestions[2]: 100000,
    }, vNow);

    expect(vReminders, hasLength(1));
    expect(vReminders.single.name, maintenanceSuggestions[0]);
    expect(vReminders.single.everyDays, 90);
    expect(vReminders.single.lastDone, vNow);
  });

  test('aucune périodicité n\'est proposée par défaut', () {
    expect(remindersFromChoices(const {}, vNow), isEmpty);
    expect(maintenancePeriods.first, 0);
  });

  test('la maison fictive a quatre pièces et trois jours de relevés', () {
    final vSensors = demoSensors(DateTime(2026, 11, 26));

    expect(vSensors, hasLength(4));
    expect(vSensors.first.readings, hasLength(36));
    expect(vSensors.first.readings.first.at, DateTime(2026, 11, 26));
    expect(demoHouse().placeOf('Salon').room, 'Salon');
  });
}
