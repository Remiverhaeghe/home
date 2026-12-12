/// Chiffrement d'une sauvegarde par mot de passe : le fichier qui part sur un cloud ou une clé USB
/// ne montre plus ni les mesures, ni les adresses, ni les identifiants Daikin.
///
/// Dérivation de la clé : PBKDF2-HMAC-SHA256 ; chiffrement : AES-256-GCM, qui détecte aussi un
/// fichier modifié. Le mot de passe n'est jamais rangé : sans lui, la sauvegarde est perdue.
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';

const encryptedBackupFormat = 'home-sauvegarde-chiffree';
const encryptedBackupVersion = 1;

/// Tours de PBKDF2 écrits dans le fichier : un fichier plus ancien se relit avec son propre nombre.
const backupKdfIterations = 120000;

/// Vrai quand [pText] est l'enveloppe d'une sauvegarde chiffrée (et pas une sauvegarde en clair).
bool isEncryptedBackup(String pText) {
  try {
    final Object? vRoot = jsonDecode(pText);

    return vRoot is Map<String, dynamic> && vRoot['format'] == encryptedBackupFormat;
  } on FormatException {
    return false;
  }
}

Future<SecretKey> _key(String pPassword, List<int> pSalt, int pIterations) => Pbkdf2(
  macAlgorithm: Hmac.sha256(),
  iterations: pIterations,
  bits: 256,
).deriveKeyFromPassword(password: pPassword, nonce: pSalt);

/// Enveloppe JSON de [pPlain] (le texte d'une sauvegarde) chiffré avec [pPassword].
Future<String> encryptBackup(
  String pPlain,
  String pPassword, {
  int pIterations = backupKdfIterations,
}) async {
  final vAlgorithm = AesGcm.with256bits();
  final vSalt = SecretKeyData.random(length: 16).bytes;
  final vBox = await vAlgorithm.encrypt(
    utf8.encode(pPlain),
    secretKey: await _key(pPassword, vSalt, pIterations),
  );

  return jsonEncode({
    'format': encryptedBackupFormat,
    'version': encryptedBackupVersion,
    'kdf': 'pbkdf2-sha256',
    'iterations': pIterations,
    'salt': base64Encode(vSalt),
    'nonce': base64Encode(vBox.nonce),
    'data': base64Encode(vBox.concatenation(nonce: false)),
  });
}

/// Texte de la sauvegarde, ou null quand le mot de passe est faux ou que le fichier a été modifié.
Future<String?> decryptBackup(String pEnvelope, String pPassword) async {
  try {
    final Object? vRoot = jsonDecode(pEnvelope);
    if (vRoot is! Map<String, dynamic> ||
        vRoot['format'] != encryptedBackupFormat ||
        vRoot['version'] != encryptedBackupVersion) {
      return null;
    }
    final vIterations = vRoot['iterations'];
    if (vIterations is! int || vIterations < 1) {
      return null;
    }
    final vSalt = base64Decode(vRoot['salt'] as String);
    final vNonce = base64Decode(vRoot['nonce'] as String);
    final vBox = SecretBox.fromConcatenation(
      base64Decode(vRoot['data'] as String),
      nonceLength: 0,
      macLength: 16,
    );
    final vPlain = await AesGcm.with256bits().decrypt(
      SecretBox(vBox.cipherText, nonce: vNonce, mac: vBox.mac),
      secretKey: await _key(pPassword, vSalt, vIterations),
    );

    return utf8.decode(vPlain);
  } on Object {
    // Mauvais mot de passe (SecretBoxAuthenticationError), fichier tronqué ou modifié
    return null;
  }
}
