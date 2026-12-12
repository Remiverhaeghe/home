import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:home/logic/backup.dart';
import 'package:home/logic/backup_crypto.dart';

void main() {
  // Peu de tours : la dérivation de clé est l'étape lente, inutile de la rejouer 120 000 fois
  const vTours = 1000;
  final vPlain = backupJson({'maison.json': '{"adresse":"192.168.1.20"}'}, DateTime(2026, 12, 12));

  test('une sauvegarde chiffrée se relit avec le bon mot de passe', () async {
    final vEnvelope = await encryptBackup(vPlain, 'un mot de passe', pIterations: vTours);

    expect(await decryptBackup(vEnvelope, 'un mot de passe'), vPlain);
  });

  test('le fichier chiffré ne montre aucune donnée en clair', () async {
    final vEnvelope = await encryptBackup(vPlain, 'un mot de passe', pIterations: vTours);

    expect(vEnvelope, isNot(contains('192.168')));
    expect(vEnvelope, isNot(contains('maison.json')));
    expect(isEncryptedBackup(vEnvelope), isTrue);
    expect(parseBackup(vEnvelope).backup, isNull);
  });

  test('un mauvais mot de passe ne donne rien', () async {
    final vEnvelope = await encryptBackup(vPlain, 'un mot de passe', pIterations: vTours);

    expect(await decryptBackup(vEnvelope, 'un autre'), isNull);
  });

  test('un fichier modifié ou abîmé ne s\'ouvre pas', () async {
    final vEnvelope = await encryptBackup(vPlain, 'un mot de passe', pIterations: vTours);
    final vMap = jsonDecode(vEnvelope) as Map<String, dynamic>;
    final vData = base64Decode(vMap['data'] as String);
    vData[0] ^= 1;
    vMap['data'] = base64Encode(vData);

    expect(await decryptBackup(jsonEncode(vMap), 'un mot de passe'), isNull);
    expect(await decryptBackup('pas du json', 'un mot de passe'), isNull);
    expect(await decryptBackup('{"format":"autre"}', 'un mot de passe'), isNull);
  });

  test('deux chiffrements du même texte diffèrent (sel et nonce tirés au hasard)', () async {
    final vA = await encryptBackup(vPlain, 'mdp', pIterations: vTours);
    final vB = await encryptBackup(vPlain, 'mdp', pIterations: vTours);

    expect(vA, isNot(vB));
  });

  test('une sauvegarde en clair n\'est pas prise pour une sauvegarde chiffrée', () {
    expect(isEncryptedBackup(vPlain), isFalse);
    expect(isEncryptedBackup('pas du json'), isFalse);
  });
}
