import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/response_times.dart';

void main() {
  final vNow = DateTime(2026, 11, 29, 12);

  ResponseSample sample(String pHost, int? pMilliseconds, {int pMinutesAgo = 5}) => ResponseSample(
    at: vNow.subtract(Duration(minutes: pMinutesAgo)),
    host: pHost,
    milliseconds: pMilliseconds,
  );

  group('fichier', () {
    test('une ligne se relit à l\'identique, échec compris', () {
      final vText = [
        responseLine(vNow, '192.168.x.20', 340),
        responseLine(vNow, '192.168.x.21', null),
      ].join('\n');

      final vSamples = parseResponses(vText);

      expect(vSamples, hasLength(2));
      expect(vSamples[0].host, '192.168.x.20');
      expect(vSamples[0].milliseconds, 340);
      expect(vSamples[0].at, vNow);
      expect(vSamples[1].failed, isTrue);
    });

    test('une ligne abîmée est ignorée, les autres sont gardées', () {
      final vText = [
        'n\'importe quoi',
        responseLine(vNow, '192.168.x.20', 120),
        '2026-11-29T12:00:00;;50',
        '2026-11-29T12:00:00;192.168.x.20;abc',
        'pas-une-date;192.168.x.20;50',
        '',
      ].join('\n');

      expect(parseResponses(vText), hasLength(1));
    });
  });

  group('résumé', () {
    test('médiane et pire temps ne comptent que les réponses réussies', () {
      final vSummary = summarizeResponses([
        sample('a', 100),
        sample('a', 300),
        sample('a', 200),
        sample('a', null),
      ], vNow).single;

      expect(vSummary.total, 4);
      expect(vSummary.failures, 1);
      expect(vSummary.medianMs, 200);
      expect(vSummary.worstMs, 300);
    });

    test('seules les 24 dernières heures comptent, sans relevé du futur', () {
      final vSummary = summarizeResponses([
        sample('a', 100),
        sample('a', 9000, pMinutesAgo: 24 * 60 + 1),
        sample('a', 9000, pMinutesAgo: -10),
      ], vNow).single;

      expect(vSummary.total, 1);
      expect(vSummary.worstMs, 100);
    });

    test('la fenêtre est réglable', () {
      final vSummary = summarizeResponses(
        [sample('a', 100), sample('a', 100, pMinutesAgo: 90)],
        vNow,
        pWindow: const Duration(hours: 1),
      ).single;

      expect(vSummary.total, 1);
    });

    test('rien dans la fenêtre : rien à résumer', () {
      expect(summarizeResponses(const [], vNow), isEmpty);
    });

    test('les appareils les plus fragiles viennent en premier', () {
      final vList = summarizeResponses([
        for (var vIndex = 0; vIndex < 5; vIndex++) sample('bon', 100),
        for (var vIndex = 0; vIndex < 5; vIndex++) sample('lent', 1000),
        sample('fragile', null),
        sample('fragile', 100),
      ], vNow);

      expect(vList.map((pDevice) => pDevice.host), ['fragile', 'lent', 'bon']);
    });
  });

  group('qualité', () {
    DeviceResponse device({int pTotal = 20, int pFailures = 0, int? pMedian = 200}) =>
        DeviceResponse(
          host: 'a',
          total: pTotal,
          failures: pFailures,
          medianMs: pMedian,
          worstMs: pMedian,
        );

    test('rapide, sans échec', () {
      expect(device().quality, ResponseQuality.good);
    });

    test('lent à partir de 800 ms de médiane', () {
      expect(device(pMedian: 799).quality, ResponseQuality.good);
      expect(device(pMedian: 800).quality, ResponseQuality.slow);
    });

    test('fragile à partir de 2 s de médiane', () {
      expect(device(pMedian: 1999).quality, ResponseQuality.slow);
      expect(device(pMedian: 2000).quality, ResponseQuality.poor);
    });

    test('plus d\'un échec sur vingt rend la liaison lente, un sur cinq la rend fragile', () {
      expect(device(pFailures: 1).quality, ResponseQuality.good);
      expect(device(pFailures: 2).quality, ResponseQuality.slow);
      expect(device(pFailures: 4).quality, ResponseQuality.poor);
    });

    test('aucune réponse réussie : fragile', () {
      expect(device(pFailures: 20, pMedian: null).quality, ResponseQuality.poor);
    });

    test('sans requête, le taux d\'échec est nul', () {
      expect(device(pTotal: 0).failureRate, 0);
    });
  });
}
