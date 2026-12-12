import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/log_anonymize.dart';

void main() {
  test('les adresses IP, pleines ou masquées, disparaissent', () {
    final vOut = anonymizeLog('clim 10.0.1.42 puis 10.0.x.43');

    expect(vOut, 'clim adresse puis adresse');
  });

  test('les identifiants Bluetooth disparaissent', () {
    expect(anonymizeLog('lien AA:BB:CC:00:11:22 perdu'), 'lien capteur perdu');
  });

  test('un nom de pièce reçoit toujours le même repère, sans tenir compte de la casse', () {
    final vOut = anonymizeLog('Salon ok, salon chaud, Chambre ok', pNames: ['Salon', 'Chambre']);

    expect(vOut, 'pièce 1 ok, pièce 1 chaud, pièce 2 ok');
  });

  test('le nom le plus long passe avant celui qu\'il contient', () {
    final vOut = anonymizeLog('Salle de bain', pNames: ['Salle', 'Salle de bain']);

    expect(vOut, 'pièce 1');
  });

  test('un nom trop court est ignoré', () {
    expect(anonymizeLog('a b', pNames: ['a']), 'a b');
  });
}
