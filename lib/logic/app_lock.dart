import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Longueur permise du code, en chiffres.
const pinMinLength = 4;
const pinMaxLength = 8;

/// Nombre de passages du hachage : de quoi ralentir un essai sans gêner la saisie.
const pinRounds = 5000;

/// Essais ratés permis avant la première attente.
const freeAttempts = 3;

/// Attente avant le premier essai refusé ; elle double à chaque échec de plus, jusqu'au plafond.
const firstLockout = Duration(seconds: 30);
const maxLockout = Duration(minutes: 15);

/// Temps passé hors de l'appli au-delà duquel elle se reverrouille.
const relockAfter = Duration(seconds: 30);

final _pinShape = RegExp(r'^\d{4,8}$');

bool isValidPin(String pPin) => _pinShape.hasMatch(pPin);

/// Sel aléatoire de 16 octets, en base 64.
String newSalt(Random pRandom) =>
    base64Encode([for (var vIndex = 0; vIndex < 16; vIndex++) pRandom.nextInt(256)]);

/// Empreinte du code : jamais le code lui-même n'est rangé.
String hashPin(String pPin, String pSalt) {
  List<int> vBytes = utf8.encode('$pSalt:$pPin');
  for (var vRound = 0; vRound < pinRounds; vRound++) {
    vBytes = sha256.convert(vBytes).bytes;
  }

  return base64Encode(vBytes);
}

/// Attente imposée après [pFailures] échecs d'affilée.
Duration lockoutAfter(int pFailures) {
  if (pFailures < freeAttempts) {
    return Duration.zero;
  }
  final vSeconds = firstLockout.inSeconds * pow(2, pFailures - freeAttempts).toInt();

  return Duration(seconds: min(vSeconds, maxLockout.inSeconds));
}

/// Ce que l'appli garde du verrou : sel, empreinte, échecs d'affilée et fin de l'attente.
class LockData {
  const LockData({required this.salt, required this.hash, this.failures = 0, this.lockedUntil});

  final String salt;
  final String hash;
  final int failures;
  final DateTime? lockedUntil;

  LockData withFailures(int pFailures, DateTime? pLockedUntil) =>
      LockData(salt: salt, hash: hash, failures: pFailures, lockedUntil: pLockedUntil);

  /// Vrai si [pPin] est le bon code. La comparaison ne s'arrête pas au premier octet différent.
  bool matches(String pPin) {
    final vGiven = utf8.encode(hashPin(pPin, salt));
    final vKept = utf8.encode(hash);
    var vDiff = vGiven.length ^ vKept.length;
    for (var vIndex = 0; vIndex < vGiven.length && vIndex < vKept.length; vIndex++) {
      vDiff |= vGiven[vIndex] ^ vKept[vIndex];
    }

    return vDiff == 0;
  }
}

String lockJson(LockData pData) => jsonEncode({
  'sel': pData.salt,
  'empreinte': pData.hash,
  'echecs': pData.failures,
  if (pData.lockedUntil != null) 'jusqua': pData.lockedUntil!.toIso8601String(),
});

/// Relit le fichier du verrou ; null s'il est illisible, ce qui laisse l'appli sans code.
LockData? parseLock(String pJson) {
  try {
    final vRoot = jsonDecode(pJson);
    if (vRoot is! Map<String, dynamic>) {
      return null;
    }
    final vSalt = vRoot['sel'];
    final vHash = vRoot['empreinte'];
    if (vSalt is! String || vHash is! String || vSalt.isEmpty || vHash.isEmpty) {
      return null;
    }
    final vFailures = vRoot['echecs'];
    final vUntil = vRoot['jusqua'];

    return LockData(
      salt: vSalt,
      hash: vHash,
      failures: vFailures is int && vFailures > 0 ? vFailures : 0,
      lockedUntil: vUntil is String ? DateTime.tryParse(vUntil) : null,
    );
  } on FormatException {
    return null;
  }
}
