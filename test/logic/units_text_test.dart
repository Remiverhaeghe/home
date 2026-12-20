import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/units.dart';
import 'package:home/logic/units_text.dart';

void main() {
  final vFahrenheit = Units(temperature: TemperatureUnit.fahrenheit);

  test('en °C, le texte reste tel quel', () {
    expect(localizeTemperatures('consigne 21,5 °C', Units()), 'consigne 21,5 °C');
  });

  test('en °F, une température se convertit', () {
    expect(localizeTemperatures('consigne 21,5 °C', vFahrenheit), 'consigne 70,7 °F');
    expect(
      localizeTemperatures('pièce à 20 °C, cible 22 °C', vFahrenheit),
      'pièce à 68,0 °F, cible 71,6 °F',
    );
    expect(localizeTemperatures('dehors -5 °C', vFahrenheit), 'dehors 23,0 °F');
  });

  test('un écart ne reçoit pas le décalage de 32', () {
    expect(
      localizeTemperatures('chute de 2,0 °C ou plus', vFahrenheit),
      'chute de 3,6 °F ou plus',
    );
    expect(
      localizeTemperatures('écart de 1,5 °C retiré', vFahrenheit),
      'écart de 2,7 °F retiré',
    );
  });
}
