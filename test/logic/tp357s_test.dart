import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/pc_pack.dart';
import 'package:home/logic/tp357.dart';
import 'package:home/logic/tp357s.dart';

void main() {
  // Octets relevés sur l'échange de l'appli du fabricant, samedi 12/12/2026 vers 13 h 47.
  test('la mise à l\'heure reprend les octets relevés', () {
    expect(
      hexOf(tp357sTimeSync(DateTime(2026, 12, 12, 13, 47, 1))),
      'a5 1a 0c 0c 0d 2f 01 06 01 5a',
    );
  });

  test('les demandes courtes reprennent les octets relevés', () {
    expect(hexOf(tp357sHello()), 'cc cc 02 01 00 00 01 04 66 66');
    expect(hexOf(tp357sInfo()), 'cc cc 04 00 00 00 04 66 66');
  });

  test('la demande d\'historique reprend les octets relevés, somme comprise', () {
    expect(
      hexOf(tp357sHistoryRequest(DateTime(2026, 12, 12, 13, 47, 2), 28800)),
      'cc cc 01 09 00 00 00 1a 0c 0c 0d 2f 02 80 70 6a 66 66',
    );
    expect(
      hexOf(tp357sHistoryRequest(DateTime(2026, 12, 12, 13, 47, 56), 28800)),
      'cc cc 01 09 00 00 00 1a 0c 0c 0d 2f 38 80 70 a0 66 66',
    );
  });

  test('la fenêtre se code sur deux octets petit-boutistes', () {
    final vBytes = tp357sHistoryRequest(DateTime(2026, 12, 12, 13, 47, 2), 1440);

    expect(vBytes.sublist(13, 15), [0xa0, 0x05]);
  });

  test('le fichier du relevé a un en-tête', () {
    expect(
      probeDump(pDevice: 'x', pLines: ['a'], pNow: DateTime(2026, 12, 12)),
      contains('lignes : 1'),
    );
  });
}
