import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/airing.dart';

void main() {
  test('sans choix, tous les Velux s\'ouvrent et la durée est celle de départ', () {
    const vSettings = AiringSettings();

    expect(vSettings.minutes, 15);
    expect(vSettings.opens('Velux salon'), isTrue);
  });

  test('avec des Velux choisis, les autres restent fermés', () {
    const vSettings = AiringSettings(minutes: 30, velux: {'Velux salon'});

    expect(vSettings.opens('Velux salon'), isTrue);
    expect(vSettings.opens('Velux chambre'), isFalse);
  });

  test('les réglages s\'écrivent et se relisent', () {
    final vBack = parseAiringSettings(
      const AiringSettings(minutes: 45, velux: {'A', 'B'}).toJson(),
    );

    expect(vBack.minutes, 45);
    expect(vBack.velux, {'A', 'B'});
    expect(parseAiringSettings(const AiringSettings().toJson()).velux, isNull);
  });

  test('un texte abîmé ou une durée hors choix reviennent aux valeurs de départ', () {
    expect(parseAiringSettings('pas du json').minutes, 15);
    expect(parseAiringSettings('{"minutes": 7}').minutes, 15);
    expect(parseAiringSettings('{"minutes": 7}').velux, isNull);
  });
}
