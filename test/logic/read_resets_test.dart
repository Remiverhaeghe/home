import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/read_health.dart';

void main() {
  final vNow = DateTime(2026, 12, 12, 20);

  test('les remises à zéro se comptent par jour', () {
    final vHealth = const ReadHealth()
        .recordReset(DateTime(2026, 12, 12, 8))
        .recordReset(DateTime(2026, 12, 12, 9))
        .recordReset(DateTime(2026, 12, 10, 9));

    expect(vHealth.resetsToday(vNow), 2);
    expect(vHealth.resetsOver(7, vNow), 3);
    expect(vHealth.resetsOver(2, vNow), 2);
  });

  test('les jours trop anciens sont retirés', () {
    final vHealth = const ReadHealth().recordReset(DateTime(2026, 11, 1)).recordReset(vNow);

    expect(vHealth.resets.keys, ['2026-12-12']);
  });

  test('les remises survivent au fichier et à un tour de plus', () {
    final vHealth = const ReadHealth()
        .recordReset(vNow)
        .record('S1', vNow, pOk: true);

    final vBack = parseReadHealth(readHealthJson(vHealth));

    expect(vBack.resetsToday(vNow), 1);
    expect(vBack.of('S1').lastOk, vNow);
  });

  test('un fichier sans remises ou avec des valeurs abîmées donne zéro', () {
    expect(parseReadHealth('{"version":1,"capteurs":{}}').resetsOver(7, vNow), 0);
    expect(
      parseReadHealth('{"version":1,"capteurs":{},"remises":{"2026-12-12":"x","2026-12-11":-1}}')
          .resetsOver(7, vNow),
      0,
    );
  });
}
