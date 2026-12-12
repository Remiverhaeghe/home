import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/archive_crypto.dart';

void main() {
  const vPlain = '{"app":"home","files":{"capteurs.json":"[]"}}';

  test('une archive chiffrée se relit avec la clé de récupération', () async {
    final vKeys = await newArchiveKeys();

    final vEnvelope = await encryptArchive(vPlain, vKeys.publicKey);

    expect(isEncryptedArchive(vEnvelope), isTrue);
    expect(vEnvelope, isNot(contains('capteurs')));
    expect(await decryptArchive(vEnvelope, vKeys.recovery), vPlain);
  });

  test('la clé se saisit avec des espaces, comme elle est montrée', () async {
    final vKeys = await newArchiveKeys();
    final vEnvelope = await encryptArchive(vPlain, vKeys.publicKey);

    expect(await decryptArchive(vEnvelope, recoveryKeyForReading(vKeys.recovery)), vPlain);
  });

  test('la clé publique se retrouve depuis la clé de récupération', () async {
    final vKeys = await newArchiveKeys();

    expect(await publicKeyOf(vKeys.recovery), vKeys.publicKey);
    expect(await publicKeyOf('trop court'), isNull);
  });

  test('une autre clé, un fichier modifié ou un texte quelconque donnent null', () async {
    final vKeys = await newArchiveKeys();
    final vOther = await newArchiveKeys();
    final vEnvelope = await encryptArchive(vPlain, vKeys.publicKey);
    final vJson = jsonDecode(vEnvelope) as Map<String, dynamic>;
    final vData = base64Decode(vJson['data'] as String);
    vData[0] ^= 1;
    final vTampered = jsonEncode({...vJson, 'data': base64Encode(vData)});

    expect(await decryptArchive(vEnvelope, vOther.recovery), isNull);
    expect(await decryptArchive(vTampered, vKeys.recovery), isNull);
    expect(await decryptArchive('pas du json', vKeys.recovery), isNull);
    expect(await decryptArchive(vEnvelope, 'abc'), isNull);
  });

  test('deux archives du même texte ne se ressemblent pas', () async {
    final vKeys = await newArchiveKeys();

    expect(
      await encryptArchive(vPlain, vKeys.publicKey),
      isNot(await encryptArchive(vPlain, vKeys.publicKey)),
    );
  });

  test('une archive en clair n\'est pas prise pour une archive chiffrée', () {
    expect(isEncryptedArchive(vPlain), isFalse);
    expect(isEncryptedArchive('x'), isFalse);
  });

  test('une clé publique illisible est refusée', () async {
    await expectLater(encryptArchive(vPlain, 'zz'), throwsArgumentError);
  });
}
