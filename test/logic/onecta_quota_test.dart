import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta_quota.dart';

void main() {
  test('sous le seuil, aucun avis', () {
    expect(onectaQuotaNotice(onectaQuotaWarning - 1), isNull);
  });

  test('au seuil, l\'avis dit où en est le quota et quand les requêtes s\'arrêtent', () {
    final vNotice = onectaQuotaNotice(onectaQuotaWarning)!;

    expect(vNotice.title, 'Cloud Onecta : 150 requêtes sur 200');
    expect(vNotice.body, contains('170'));
    expect(vNotice.body, contains('195'));
  });

  test('les niveaux : sous le seuil, approche, juste avant l\'arrêt des commandes', () {
    expect(onectaQuotaLevel(149), 0);
    expect(onectaQuotaLevel(150), 1);
    expect(onectaQuotaLevel(189), 1);
    expect(onectaQuotaLevel(190), 2);
  });

  test('au second seuil, l\'avis dit combien de requêtes il reste avant les commandes', () {
    expect(onectaQuotaNotice(190)!.body, contains('Plus que 5 requêtes'));
    expect(onectaQuotaNotice(195)!.body, contains('arrêtées'));
  });
}
