/// Nom d'une erreur pour les journaux : son type, sans rien qui puisse contenir un secret (adresse,
/// jeton, réponse d'un serveur). Seule exception : l'`Exception` simple que lève une bibliothèque
/// avec un texte court (« Bluetooth must be turned on »), qui dit à elle seule ce qui ne va pas.
library;

const _maxMessage = 60;

String errorKind(Object pError) {
  final vType = pError.runtimeType.toString();
  if (vType != '_Exception') {
    return vType;
  }
  final vText = pError.toString().replaceFirst('Exception: ', '').trim();
  if (vText.isEmpty || vText.contains(RegExp(r'[\n/:@=]')) || vText.length > _maxMessage) {
    return vType;
  }

  return '$vType, $vText';
}
