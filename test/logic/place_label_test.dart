import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/place_label.dart';

void main() {
  test('la pièce et le nom du capteur sont réunis', () {
    expect(placeLabel('Salon', 'TP357 fenêtre'), 'Salon (TP357 fenêtre)');
  });

  test('un capteur qui porte le nom de sa pièce ne la répète pas', () {
    expect(placeLabel('Salon', 'Salon'), 'Salon');
    expect(placeLabel(' Salle de bain ', 'salle de bain'), 'Salle de bain');
  });

  test('un nom de capteur vide laisse la pièce seule', () {
    expect(placeLabel('Cellier', '  '), 'Cellier');
  });
}
