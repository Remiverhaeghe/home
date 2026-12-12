import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/tp357s_history.dart';

/// Trame de 20 octets : 6 relevés (température en dixièmes, humidité) puis 2 octets inutiles.
List<int> _frame(List<(int, int)> pRecords) => [
  for (final (vTemp, vHumidity) in pRecords) ...[vTemp & 0xff, (vTemp >> 8) & 0xff, vHumidity],
  0xaa,
  0x00,
];

void main() {
  // Demande à 13 h 47 : l'en-tête porte 4 relevés dès 13 h 46, la première trame suivante dès
  // 12 h 56 (50 minutes plus tôt), la deuxième dès 12 h 06.
  final vNow = DateTime(2026, 12, 12, 13, 47, 20);
  final vHeader = [
    0xcc, 0xcc, 0x01, 0x81, 0x51, 0x01, 0x00, //
    201, 0, 44, 200, 0, 44, 199, 0, 43, 200, 0, 43, 0xc8,
  ];
  final vFirst = _frame([(190, 40), (190, 40), (189, 41), (189, 41), (188, 41), (188, 42)]);
  final vSecond = _frame([(-5, 30), (0, 31), (10, 32), (20, 33), (30, 34), (40, 35)]);

  test('les relevés sont datés d\'après l\'heure de la demande et l\'écart entre trames', () {
    final vReadings = decodeTp357sHistory(
      [
        [0xc2, 0x00, 0x00, 0xc9, 0x00, 0x2c, 0x2c],
        [0xa5, 0x01, 0x13, 0x5a],
        vHeader,
        vFirst,
        vSecond,
      ],
      vNow,
      pSpacingMinutes: 50,
    );

    expect(vReadings, hasLength(16));
    expect(vReadings.first.at, DateTime(2026, 12, 12, 12, 1));
    expect(vReadings.last.at, DateTime(2026, 12, 12, 13, 46));
    final vNewest = vReadings.last;
    expect(vNewest.temp, 20.1);
    expect(vNewest.humidity, 44);
    final vAt1256 = vReadings.firstWhere(
      (pReading) => pReading.at == DateTime(2026, 12, 12, 12, 56),
    );
    expect(vAt1256.temp, 19.0);
    expect(vAt1256.humidity, 40);
    final vAt1250 = vReadings.firstWhere(
      (pReading) => pReading.at == DateTime(2026, 12, 12, 12, 51),
    );
    expect(vAt1250.temp, 18.8);
  });

  test('une température négative se lit en complément à deux', () {
    final vReadings = decodeTp357sHistory([vHeader, vFirst, vSecond], vNow, pSpacingMinutes: 50);
    final vFrost = vReadings.firstWhere((pReading) => pReading.at == DateTime(2026, 12, 12, 12, 6));

    expect(vFrost.temp, -0.5);
  });

  test('les trames avant l\'en-tête et les relevés hors limites sont ignorés', () {
    final vBad = _frame([(900, 40), (190, 120), (190, 40), (190, 40), (190, 40), (190, 40)]);
    final vReadings = decodeTp357sHistory([vFirst, vHeader, vBad], vNow, pSpacingMinutes: 50);

    expect(vReadings, hasLength(4 + 4));
  });

  test('quand la réponse reprend au début, seule la dernière reprise compte', () {
    final vReadings = decodeTp357sHistory(
      [vHeader, vFirst, vHeader, vHeader, vFirst, vSecond],
      vNow,
      pSpacingMinutes: 50,
    );

    expect(vReadings, hasLength(16));
    expect(tp357sDataFrames([vHeader, vFirst, vHeader, vHeader, vFirst, vSecond]), 2);
  });

  test('l\'écart entre trames se déduit de la fenêtre et du nombre de trames', () {
    expect(tp357sSpacing(28800, 576), 50);
    expect(tp357sSpacing(1440, 240), 6);
    expect(tp357sSpacing(60, 0), 1);
    expect(tp357sSpacing(60, 500), 1);
  });

  test('les trames d\'une fenêtre se retrouvent dans les lignes du relevé', () {
    final vLines = [
      'heure a5 1a',
      'fenêtre 28800 minutes',
      'historique cc cc',
      'notification cc cc 01 81',
      'notification 0a 0B',
      'fenêtre 1440 minutes',
      'notification ff',
    ];

    expect(tp357sFramesOfWindow(vLines, 28800), [
      [0xcc, 0xcc, 0x01, 0x81],
      [0x0a, 0x0b],
    ]);
    expect(tp357sFramesOfWindow(vLines, 1440), [
      [0xff],
    ]);
    expect(tp357sFramesOfWindow(vLines, 60), isEmpty);
  });

  test('le relevé d\'historique donne un relevé par tranche de 10 minutes', () {
    String hex(List<int> pBytes) =>
        pBytes.map((pByte) => pByte.toRadixString(16).padLeft(2, '0')).join(' ');
    // Fenêtre de 100 minutes en 2 trames de données : écart de 50 minutes, comme dans les autres tests
    final vLines = [
      'fenêtre 100 minutes',
      'notification ${hex(vHeader)}',
      'notification ${hex(vFirst)}',
      'notification ${hex(vSecond)}',
    ];

    final vReadings = readingsFromProbe(vLines, [100, 60], vNow);

    expect(vReadings.map((pReading) => pReading.at).toList(), [
      DateTime(2026, 12, 12, 12, 1),
      DateTime(2026, 12, 12, 12, 51),
      DateTime(2026, 12, 12, 13, 43),
    ]);
  });
}
