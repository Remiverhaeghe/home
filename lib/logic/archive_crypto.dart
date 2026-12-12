/// Chiffrement de l'archive automatique par clé de récupération : l'appli ne garde que la clé
/// publique, donc le téléphone ne peut plus relire l'archive ; la clé de récupération, montrée une
/// seule fois, est nécessaire pour la restaurer.
///
/// Échange de clés X25519 avec une clé éphémère par archive, dérivation HKDF-SHA256, chiffrement
/// AES-256-GCM (qui détecte aussi un fichier modifié).
library;

import 'dart:convert';

import 'package:cryptography/cryptography.dart';

const encryptedArchiveFormat = 'home-archive-chiffree';
const encryptedArchiveVersion = 1;

const _hkdfInfo = 'home-archive-chiffree-v1';

/// Clé de récupération (à noter) et clé publique (rangée dans l'appli) qui lui correspond.
typedef ArchiveKeys = ({String recovery, String publicKey});

/// Vrai quand [pText] est l'enveloppe d'une archive chiffrée.
bool isEncryptedArchive(String pText) {
  try {
    final Object? vRoot = jsonDecode(pText);

    return vRoot is Map<String, dynamic> && vRoot['format'] == encryptedArchiveFormat;
  } on FormatException {
    return false;
  }
}

String _encode(List<int> pBytes) => base64Url.encode(pBytes).replaceAll('=', '');

List<int>? _decode(String pText) {
  try {
    final vClean = pText.replaceAll(RegExp(r'\s'), '');

    return base64Url.decode(base64Url.normalize(vClean));
  } on FormatException {
    return null;
  }
}

/// Clé de récupération mise en forme pour la lecture : groupes de huit caractères.
String recoveryKeyForReading(String pRecovery) => [
  for (var vAt = 0; vAt < pRecovery.length; vAt += 8)
    pRecovery.substring(vAt, vAt + 8 > pRecovery.length ? pRecovery.length : vAt + 8),
].join(' ');

Future<String> _publicOf(List<int> pSeed) async {
  final vPair = await X25519().newKeyPairFromSeed(pSeed);

  return _encode((await vPair.extractPublicKey()).bytes);
}

/// Nouvelle clé de récupération, avec sa clé publique.
Future<ArchiveKeys> newArchiveKeys() async {
  final vSeed = SecretKeyData.random(length: 32).bytes;

  return (recovery: _encode(vSeed), publicKey: await _publicOf(vSeed));
}

/// Clé publique de [pRecovery] ; null quand le texte n'est pas une clé de récupération.
Future<String?> publicKeyOf(String pRecovery) async {
  final vSeed = _decode(pRecovery);

  return vSeed == null || vSeed.length != 32 ? null : _publicOf(vSeed);
}

Future<SecretKey> _derive(SecretKey pShared) => Hkdf(
  hmac: Hmac.sha256(),
  outputLength: 32,
).deriveKey(secretKey: pShared, nonce: const [], info: utf8.encode(_hkdfInfo));

/// Enveloppe JSON de [pPlain] (le texte d'une archive) chiffré pour la clé publique [pPublicKey].
Future<String> encryptArchive(String pPlain, String pPublicKey) async {
  final vPublic = _decode(pPublicKey);
  if (vPublic == null || vPublic.length != 32) {
    throw ArgumentError('clé publique illisible');
  }
  final vX = X25519();
  final vEphemeral = await vX.newKeyPair();
  final vShared = await vX.sharedSecretKey(
    keyPair: vEphemeral,
    remotePublicKey: SimplePublicKey(vPublic, type: KeyPairType.x25519),
  );
  final vBox = await AesGcm.with256bits().encrypt(
    utf8.encode(pPlain),
    secretKey: await _derive(vShared),
  );

  return jsonEncode({
    'format': encryptedArchiveFormat,
    'version': encryptedArchiveVersion,
    'ephemeral': _encode((await vEphemeral.extractPublicKey()).bytes),
    'nonce': base64Encode(vBox.nonce),
    'data': base64Encode(vBox.concatenation(nonce: false)),
  });
}

/// Texte de l'archive, ou null quand la clé est fausse ou que le fichier a été modifié.
Future<String?> decryptArchive(String pEnvelope, String pRecovery) async {
  try {
    final Object? vRoot = jsonDecode(pEnvelope);
    final vSeed = _decode(pRecovery);
    if (vRoot is! Map<String, dynamic> ||
        vRoot['format'] != encryptedArchiveFormat ||
        vRoot['version'] != encryptedArchiveVersion ||
        vSeed == null ||
        vSeed.length != 32) {
      return null;
    }
    final vEphemeral = _decode(vRoot['ephemeral'] as String);
    if (vEphemeral == null) {
      return null;
    }
    final vX = X25519();
    final vShared = await vX.sharedSecretKey(
      keyPair: await vX.newKeyPairFromSeed(vSeed),
      remotePublicKey: SimplePublicKey(vEphemeral, type: KeyPairType.x25519),
    );
    final vBox = SecretBox.fromConcatenation(
      base64Decode(vRoot['data'] as String),
      nonceLength: 0,
      macLength: 16,
    );
    final vPlain = await AesGcm.with256bits().decrypt(
      SecretBox(vBox.cipherText, nonce: base64Decode(vRoot['nonce'] as String), mac: vBox.mac),
      secretKey: await _derive(vShared),
    );

    return utf8.decode(vPlain);
  } on Object {
    // Mauvaise clé (SecretBoxAuthenticationError), fichier tronqué ou modifié
    return null;
  }
}
