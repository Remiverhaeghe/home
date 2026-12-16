import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heat_keeping.dart';
import 'package:home/logic/reading.dart';

/// Nuits où la pièce part de 20 °C et perd [pRate] °C par heure pendant 6 h, dehors à [pOutside].
List<Reading> nights(double pRate, {int pNights = 4}) => [
  for (var vNight = 0; vNight < pNights; vNight++) ...[
    for (var vHour = 0; vHour <= 6; vHour++)
      Reading(
        at: DateTime(2026, 12, 1 + vNight, 22 + vHour),
        temp: 20 - pRate * vHour,
        humidity: 50,
      ),
    // Le chauffage repart le matin : la baisse s'arrête là
    Reading(at: DateTime(2026, 12, 2 + vNight, 8), temp: 20, humidity: 50),
  ],
];

List<Reading> outside(double pTemp, {int pNights = 4}) => [
  for (var vDay = 0; vDay <= pNights + 1; vDay++)
    for (var vHour = 0; vHour < 24; vHour += 2)
      Reading(at: DateTime(2026, 12, 1 + vDay, vHour), temp: pTemp, humidity: 80),
];

void main() {
  test('la constante de temps rapporte la baisse à l\'écart avec dehors', () {
    // Dedans 18,5 °C en moyenne, dehors 0 °C : 0,5 °C par heure donne τ = 37 h
    final vKeeping = heatKeeping(nights(0.5), outside(0))!;

    expect(vKeeping.spans, 4);
    expect(vKeeping.tauHours, closeTo(37, 0.1));
    expect(vKeeping.score, 3);
    expect(vKeeping.timeToLoseOne(18.5, 0), const Duration(minutes: 120));
    expect(vKeeping.timeToLoseOne(18.5, 18.5), isNull);
  });

  test('la même baisse par temps doux veut dire une pièce qui perd vite', () {
    expect(heatKeeping(nights(0.5), outside(12))!.score, 1);
  });

  test('sans météo, sans écart ou sans assez de baisses, pas de note', () {
    expect(heatKeeping(nights(0.5), const []), isNull);
    expect(heatKeeping(nights(0.5), outside(17)), isNull);
    expect(heatKeeping(nights(0.5, pNights: 2), outside(0, pNights: 2)), isNull);
    expect(heatKeeping(const [], outside(0)), isNull);
  });

  test('la note suit les paliers de la constante de temps', () {
    expect(const HeatKeeping(tauHours: 10, spans: 3).score, 1);
    expect(const HeatKeeping(tauHours: 15, spans: 3).score, 2);
    expect(const HeatKeeping(tauHours: 60, spans: 3).score, 4);
    expect(const HeatKeeping(tauHours: 200, spans: 3).score, 5);
  });

  test('la météo prise est la plus proche, à moins de 3 heures', () {
    final vOutdoor = [
      Reading(at: DateTime(2026, 12, 1, 6), temp: 2, humidity: 80),
      Reading(at: DateTime(2026, 12, 1, 9), temp: 5, humidity: 80),
    ];

    expect(outdoorAt(vOutdoor, DateTime(2026, 12, 1, 8)), 5);
    expect(outdoorAt(vOutdoor, DateTime(2026, 12, 1, 15)), isNull);
  });
}
