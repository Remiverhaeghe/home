import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta.dart';
import 'package:home/logic/onecta_change.dart';

OnectaClim _clim({
  bool on = false,
  OnectaMode? mode = OnectaMode.heating,
  double? setpoint = 20,
  double? room,
  bool online = true,
}) => OnectaClim(
  deviceId: 'd',
  embeddedId: 'climateControl',
  name: 'Salle de bain',
  on: on,
  mode: mode,
  setpoint: setpoint,
  roomTemp: room,
  online: online,
);

void main() {
  group('onectaChangeText', () {
    test('rien ne change', () {
      expect(onectaChangeText(_clim(), _clim()), isNull);
    });

    test('marche, mode et consigne se disent ensemble', () {
      expect(
        onectaChangeText(
          _clim(),
          _clim(on: true, mode: OnectaMode.cooling, setpoint: 28),
        ),
        'marche, mode froid, consigne 28,0 °C',
      );
    });

    test('l\'arrêt se dit', () {
      expect(onectaChangeText(_clim(on: true), _clim()), 'arrêt');
    });

    test('une valeur inconnue d\'un côté ne compte pas comme un changement', () {
      expect(onectaChangeText(_clim(setpoint: null), _clim(setpoint: 21)), isNull);
      expect(onectaChangeText(_clim(mode: null), _clim(mode: OnectaMode.dry)), isNull);
    });

    test('une unité hors ligne n\'a pas d\'état connu', () {
      expect(onectaChangeText(_clim(online: false), _clim(on: true)), isNull);
      expect(onectaChangeText(_clim(), _clim(on: true, online: false)), isNull);
    });
  });

  group('onectaReadSummary', () {
    test('donne l\'état lu, consigne et pièce comprises', () {
      expect(
        onectaReadSummary(_clim(on: true, setpoint: 28, room: 27.5)),
        'Salle de bain : marche, mode chaud, consigne 28,0 °C, pièce 27,5 °C',
      );
    });

    test('hors ligne et valeurs absentes', () {
      expect(onectaReadSummary(_clim(online: false)), 'Salle de bain : hors ligne');
      expect(
        onectaReadSummary(_clim(mode: null, setpoint: null)),
        'Salle de bain : arrêt',
      );
    });
  });
}
