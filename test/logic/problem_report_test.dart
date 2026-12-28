import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/heating_costs.dart';
import 'package:home/logic/probes.dart';
import 'package:home/logic/problem_report.dart';
import 'package:home/logic/read_health.dart';
import 'package:home/logic/round_trace.dart';

void main() {
  final vNow = DateTime(2026, 12, 7, 14, 5);

  String report({
    ReadHealth pHealth = const ReadHealth(),
    int pMinutes = 5,
    OffPeak? pQuiet,
    String pErrors = '',
    String pDetail = '',
  }) => buildProblemReport(
    pNow: vNow,
    pVersion: '0.1.0',
    pHealth: pHealth,
    pReadMinutes: pMinutes,
    pQuiet: pQuiet,
    pSummaryOn: true,
    pErrors: pErrors,
    pDetail: pDetail,
  );

  test('le rapport donne version, date et réglages', () {
    final vText = report(
      pMinutes: autoReadInterval,
      pQuiet: const OffPeak(startHour: 22, endHour: 7),
    );

    expect(vText, contains('Version : 0.1.0'));
    expect(vText, contains('Date : 2026-12-07 14:05'));
    expect(vText, contains('Relevé : automatique'));
    expect(vText, contains('Heures silencieuses : de 22 h à 7 h'));
    expect(vText, contains('Résumé du matin : oui'));
  });

  test('un rapport sans rien le dit clairement', () {
    final vText = report();

    expect(vText, contains('Relevé : toutes les 5 minutes'));
    expect(vText, contains('Heures silencieuses : aucune'));
    expect(vText, contains('Aucun tour de relevé noté.'));
    expect(vText, contains('Aucune.'));
    expect(vText, contains('Vide : activer le journal détaillé'));
  });

  test('chaque capteur montre son dernier relevé, sa série et sa liaison', () {
    var vHealth = const ReadHealth().record('Salon', vNow, pOk: true);
    for (var vIndex = 0; vIndex < 6; vIndex++) {
      vHealth = vHealth.record('Salon', vNow, pOk: false);
    }

    final vText = report(pHealth: vHealth);

    expect(vText, contains('Salon : dernier relevé 2026-12-07 14:05, 6 tours manqués d\'affilée'));
    expect(vText, contains('aujourd\'hui 1 réussis et 6 manqués, liaison perdue'));
    expect(vText, isNot(contains('sans aucun capteur')));
    expect(
      report(pHealth: vHealth.markAway(['Salon'], vNow)),
      contains('aujourd\'hui 1 réussis et 5 manqués, 1 sans aucun capteur (téléphone loin ?)'),
    );
  });

  test('le journal détaillé est coupé à ses dernières lignes', () {
    final vDetail = [for (var vIndex = 1; vIndex <= 250; vIndex++) 'ligne $vIndex'].join('\n');

    final vText = report(pDetail: vDetail, pErrors: 'Erreur A');

    expect(vText, contains('Erreur A'));
    expect(vText, contains('les 200 dernières lignes'));
    expect(vText, contains('ligne 250'));
    expect(vText, contains('ligne 51'));
    expect(vText, isNot(contains('ligne 50\n')));
  });

  test('les sondes sont résumées sans l\'adresse des clims', () {
    final vProbes = const ProbeLog()
        .record('poele', vNow, 24)
        .record(acProbeId('192.168.1.40'), vNow, 21, pHumidity: 45);

    final vText = buildProblemReport(
      pNow: vNow,
      pVersion: '0.1.0',
      pHealth: const ReadHealth(),
      pReadMinutes: 5,
      pQuiet: null,
      pSummaryOn: true,
      pErrors: '',
      pDetail: '',
      pProbes: vProbes,
    );

    expect(vText, contains('poêle : 1 relevés, dernier 2026-12-07 14:05'));
    expect(vText, contains('clim 1 : 1 relevés, dernier 2026-12-07 14:05, humidité donnée'));
    expect(vText, isNot(contains('192.168')));
  });

  test('sans sonde, le rapport le dit', () {
    expect(report(), contains('Aucun relevé de sonde.'));
  });

  test('sans trace, le rapport dit qu\'aucun tour n\'est noté', () {
    final vText = report();

    expect(vText, contains('Tours Bluetooth'));
    expect(vText, contains('Aucun tour noté dans les 24 dernières heures.'));
  });

  test('avec une trace, le rapport donne le bilan des tours', () {
    final vText = buildProblemReport(
      pNow: vNow,
      pVersion: '0.1.0',
      pHealth: const ReadHealth(),
      pReadMinutes: 5,
      pQuiet: null,
      pSummaryOn: true,
      pErrors: '',
      pDetail: '',
      pRounds: [
        RoundTrace(
          at: DateTime(2026, 12, 7, 13),
          gapSeconds: 300,
          seconds: 70,
          dueMinutes: 5,
          radio: 'unknown',
          appOpen: false,
          exempt: true,
          expected: 4,
          heard: 0,
          read: 0,
          events: 0,
        ),
      ],
    );

    expect(vText, contains('1 tours : 0 complets, 0 partiels, 1 sans aucune mesure'));
    expect(vText, contains('Sans mesure : 0 appli ouverte, 1 appli fermée'));
  });
}
