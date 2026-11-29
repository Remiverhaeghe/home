import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/saints.dart';
import 'package:home/logic/saints_data.dart';

void main() {
  test('le calendrier compte un nom par jour, 29 février compris', () {
    expect(saintsByMonth.length, 12);
    expect(
      [for (final vMonth in saintsByMonth) vMonth.length],
      [
        31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31, //
      ],
    );
    expect(
      saintsByMonth.expand((pMonth) => pMonth).every((pName) => pName.trim().isNotEmpty),
      isTrue,
    );
  });

  test('le saint du jour suit la date', () {
    expect(saintOfDay(DateTime(2026, 11, 29)), 'Saturnin');
    expect(saintOfDay(DateTime(2026, 1, 1)), 'Marie, Mère de Dieu');
    expect(saintOfDay(DateTime(2026, 12, 25)), 'Noël');
    expect(saintOfDay(DateTime(2028, 2, 29)), 'Auguste');
    expect(saintOfDay(DateTime(2026, 7, 14)), 'Camille');
  });

  test('Pâques tombe aux bonnes dates', () {
    expect(easterSunday(2024), DateTime(2024, 3, 31));
    expect(easterSunday(2025), DateTime(2025, 4, 20));
    expect(easterSunday(2026), DateTime(2026, 4, 5));
    expect(easterSunday(2027), DateTime(2027, 3, 28));
  });

  test('les fêtes mobiles suivent Pâques', () {
    expect(feastsOfDay(DateTime(2026, 4, 5)), ['Pâques']);
    expect(feastsOfDay(DateTime(2026, 4, 6)), ['Lundi de Pâques']);
    expect(feastsOfDay(DateTime(2026, 5, 14)), ['Ascension']);
    expect(feastsOfDay(DateTime(2026, 5, 24)), ['Pentecôte']);
    expect(feastsOfDay(DateTime(2026, 5, 25)), ['Lundi de Pentecôte']);
    expect(feastsOfDay(DateTime(2026, 2, 18)), ['Mercredi des Cendres']);
    expect(feastsOfDay(DateTime(2026, 3, 29)), ['Dimanche des Rameaux']);
    expect(feastsOfDay(DateTime(2026, 4, 3)), ['Vendredi saint']);
  });

  test('les fêtes civiles et les fêtes des parents', () {
    expect(feastsOfDay(DateTime(2026, 1, 1)), ['Jour de l\'An']);
    expect(feastsOfDay(DateTime(2026, 5, 1)), ['Fête du Travail']);
    expect(feastsOfDay(DateTime(2026, 7, 14)), ['Fête nationale']);
    expect(feastsOfDay(DateTime(2026, 11, 11)), ['Armistice 1918']);
    // Dernier dimanche de mai 2026 : le 31, la Pentecôte étant le 24
    expect(feastsOfDay(DateTime(2026, 5, 31)), ['Fête des mères']);
    // 2024 : la Pentecôte tombe le 19 mai ; le dernier dimanche de mai est le 26
    expect(feastsOfDay(DateTime(2024, 5, 26)), ['Fête des mères']);
    expect(feastsOfDay(DateTime(2026, 6, 21)), ['Fête des pères']);
    expect(feastsOfDay(DateTime(2026, 11, 29)), isEmpty);
  });

  test(
    'quand la Pentecôte tombe le dernier dimanche de mai, la fête des mères passe au 7 juin',
    () {
      // 2009 : Pâques le 12 avril, Pentecôte le 31 mai
      expect(easterSunday(2009), DateTime(2009, 4, 12));
      expect(feastsOfDay(DateTime(2009, 5, 31)), ['Pentecôte']);
      expect(feastsOfDay(DateTime(2009, 6, 7)), ['Fête des mères']);
    },
  );
}
