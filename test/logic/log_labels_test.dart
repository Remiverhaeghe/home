import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/ac_units.dart';
import 'package:home/logic/house.dart';
import 'package:home/logic/log_labels.dart';
import 'package:home/storage/detail_log.dart';

void main() {
  const vHouse = House(
    places: {
      'TP357S (1A2B)': SensorPlace(room: 'Salon', floor: 0),
      'TP357 (9F9F)': SensorPlace(room: 'Chambre', floor: 1),
      'Jardin': SensorPlace(outdoor: true),
      'Sans lieu': SensorPlace(),
    },
  );

  test('le lieu d\'un capteur dit la pièce et l\'étage, ou l\'extérieur', () {
    expect(placeLabel(vHouse.placeOf('TP357S (1A2B)')), 'Salon, rez-de-chaussée');
    expect(placeLabel(vHouse.placeOf('TP357 (9F9F)')), 'Chambre, 1er étage');
    expect(placeLabel(vHouse.placeOf('Jardin')), 'extérieur');
    expect(placeLabel(const SensorPlace(room: 'Cave', floor: -1)), 'Cave, sous-sol');
    expect(placeLabel(const SensorPlace(floor: 3)), 'combles');
    expect(placeLabel(vHouse.placeOf('Inconnu')), isEmpty);
  });

  test('une ligne reçoit le lieu après le nom du capteur, une seule fois', () {
    final vLabels = buildLogLabels(vHouse, const []);

    expect(
      vLabels.decorate('capteur 2 TP357S (1A2B)'),
      'capteur 2 TP357S (1A2B) · Salon, rez-de-chaussée',
    );
    expect(
      vLabels.decorate(vLabels.decorate('mesure de TP357S (1A2B) reçue')),
      'mesure de TP357S (1A2B) · Salon, rez-de-chaussée reçue',
    );
    expect(vLabels.decorate('rien à voir'), 'rien à voir');
    expect(vLabels.decorate('Sans lieu : ok'), 'Sans lieu : ok');
  });

  test('une clim est reconnue par son adresse masquée, avec le lieu de son capteur', () {
    final vLabels = buildLogLabels(vHouse, const [
      AcUnit(name: 'Salon', host: '192.168.1.42', sensorName: 'TP357S (1A2B)'),
      AcUnit(name: 'Bureau', host: '192.168.1.43'),
    ]);

    expect(
      vLabels.decorate('clim 192.168.x.42 : réponse en 80 ms'),
      'clim 192.168.x.42 · clim Salon, Salon, rez-de-chaussée : réponse en 80 ms',
    );
    expect(vLabels.decorate('192.168.x.43 muet'), '192.168.x.43 · clim Bureau muet');
  });

  test(
    'le journal en fichier écrit le lieu lu dans maison.json, sans l\'attendre à chaque ligne',
    () async {
      final vFolder = Directory.systemTemp.createTempSync('detail_labels');
      addTearDown(() => vFolder.deleteSync(recursive: true));
      File('${vFolder.path}/maison.json').writeAsStringSync(houseJson(vHouse));
      final vLog = FileDetailLog(vFolder, pNow: () => DateTime(2026, 12, 5, 8));
      await vLog.setOn(pOn: true);

      await vLog.note('capteur 1 TP357S (1A2B)', 'connexion : connected');

      expect(
        await vLog.read(),
        '2026-12-05 08:00:00 [capteur 1 TP357S (1A2B) · Salon, rez-de-chaussée] connexion : connected',
      );
    },
  );
}
