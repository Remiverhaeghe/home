/// Alerte avant que le quota de requêtes du cloud Onecta ne bloque les commandes.
library;

import 'onecta_account.dart';

/// Nombre de requêtes du jour à partir duquel la limite approche : l'écran passe au rouge et une
/// notification part.
const onectaQuotaWarning = 150;

/// Texte de la notification du quota ; null tant que [pUsed] est sous le seuil.
({String title, String body})? onectaQuotaNotice(int pUsed) {
  if (pUsed < onectaQuotaWarning) {
    return null;
  }

  return (
    title: 'Cloud Onecta : $pUsed requêtes sur ${OnectaBudget.limit}',
    body:
        'La limite du jour approche. Les lectures s\'arrêtent à ${OnectaBudget.pollStop} et les '
        'commandes à ${OnectaBudget.commandStop} jusqu\'à demain (minuit UTC).',
  );
}
