import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/alert_history.dart';
import 'package:home/logic/alerts.dart';
import 'package:home/logic/daikin.dart';
import 'package:home/logic/house_timeline.dart';
import 'package:home/logic/journal_filter.dart';
import 'package:home/logic/notes.dart';
import 'package:home/logic/site_journal.dart';

void main() {
  DaikinControl control({bool pPower = true, String pMode = '3', String pSetpoint = '22.0'}) =>
      DaikinControl(
        power: pPower,
        modeCode: pMode,
        setpoint: pSetpoint,
        humidity: '0',
        fanRate: 'A',
        fanDirection: '0',
      );

  group('texte d\'un changement de clim', () {
    test('sans état connu avant, tout est dit', () {
      expect(acChangeText(null, control()), 'marche, mode froid, consigne 22,0 °C');
    });

    test('seule la consigne change', () {
      expect(acChangeText(control(), control(pSetpoint: '23.5')), 'consigne 23,5 °C');
    });

    test('marche et arrêt', () {
      expect(acChangeText(control(pPower: false), control()), 'marche');
      expect(acChangeText(control(), control(pPower: false)), 'arrêt');
    });

    test('le mode est nommé en français', () {
      expect(acChangeText(control(), control(pMode: '4')), 'mode chaud');
      expect(acChangeText(control(), control(pMode: '0')), 'mode automatique');
      expect(acChangeText(control(), control(pMode: '2', pSetpoint: 'M')), 'mode sec');
    });

    test('rien ne change : pas d\'événement', () {
      expect(acChangeText(control(), control()), isNull);
    });
  });

  group('chronologie', () {
    JournalEntry line(int pHour, String pTopic, String pMessage) =>
        JournalEntry(at: DateTime(2026, 11, 29, pHour), topic: pTopic, message: pMessage);

    test(
      'les notes de pièce et le séchage entrent dans la chronologie, le plus récent d\'abord',
      () {
        final vEvents = houseTimeline(
          journal: [line(8, eventTopic, 'clim : marche')],
          notes: [
            HouseNote(at: DateTime(2026, 11, 20), text: 'Chape coulée', room: 'Salon'),
            HouseNote(at: DateTime(2026, 11, 21), text: 'Fenêtre changée'),
          ],
          drying: {'Salon': DateTime(2026, 11, 21, 18)},
        );

        expect(vEvents.first.kind, TimelineKind.command);
        expect(vEvents[1].site?.kind, SiteKind.drying);
        expect(vEvents[2].site?.text, 'Chape coulée');
        expect(vEvents, hasLength(3));
      },
    );

    test('seuls les événements du journal sont retenus', () {
      expect(journalEventKind(line(8, eventTopic, 'clim : marche')), TimelineKind.command);
      expect(journalEventKind(line(8, 'poele', 'x : étape 2')), TimelineKind.stage);
      expect(journalEventKind(line(8, 'poele', 'x : réponse en 90 ms')), isNull);
      expect(journalEventKind(line(8, 'mode', 'rôle de l\'appareil : relay')), TimelineKind.mode);
      expect(journalEventKind(line(8, 'clim', 'x : réponse en 90 ms')), isNull);
      expect(journalEventKind(line(8, 'service', 'tour terminé')), isNull);
    });

    test('alertes et événements se mêlent, le plus récent d\'abord', () {
      final vEvents = houseTimeline(
        alerts: [
          AlertEntry(at: DateTime(2026, 11, 29, 9), sensorName: 'Salon', kind: AlertKind.frost),
        ],
        journal: [
          line(8, eventTopic, 'clim 192.168.x.20 : marche'),
          line(10, 'poele', '192.168.x.60 : étape 7'),
          line(11, 'service', 'tour terminé'),
        ],
      );

      expect(vEvents.map((pEvent) => pEvent.kind), [
        TimelineKind.stage,
        TimelineKind.alert,
        TimelineKind.command,
      ]);
      expect(vEvents[1].alert!.sensorName, 'Salon');
      expect(vEvents.last.text, 'clim 192.168.x.20 : marche');
    });

    test('sans rien, la chronologie est vide', () {
      expect(houseTimeline(), isEmpty);
    });
  });
}
