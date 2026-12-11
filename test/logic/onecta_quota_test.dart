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
}
