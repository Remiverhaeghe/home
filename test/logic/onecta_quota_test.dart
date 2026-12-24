import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/onecta_quota.dart';
import 'package:home/logic/onecta_account.dart';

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

  test('la notification du quota existe en anglais', () {
    final vWarning = onectaQuotaNotice(onectaQuotaWarning, pLanguage: 'en')!;
    final vLeft = onectaQuotaNotice(190, pLanguage: 'en')!;
    final vStopped = onectaQuotaNotice(OnectaBudget.limit, pLanguage: 'en')!;

    expect(vWarning.title, startsWith('Onecta cloud: '));
    expect(vWarning.body, contains('daily limit'));
    expect(vLeft.body, contains('Only 5 requests left'));
    expect(vStopped.body, contains('Commands are stopped'));
  });
}
