/// Alerte avant que le quota de requêtes du cloud Onecta ne bloque les commandes.
library;

import 'onecta_account.dart';

/// Nombre de requêtes du jour à partir duquel la limite approche : l'écran passe au rouge et une
/// notification part.
const onectaQuotaWarning = 150;

/// Nombre de requêtes du jour à partir duquel la seconde alerte part : les commandes s'arrêtent à
/// [OnectaBudget.commandStop], quelques requêtes plus loin.
const onectaQuotaLast = 190;

/// Niveau d'alerte du quota : 0 sous le premier seuil, 1 à l'approche de la limite, 2 juste avant
/// l'arrêt des commandes.
int onectaQuotaLevel(int pUsed) {
  if (pUsed >= onectaQuotaLast) {
    return 2;
  }

  return pUsed >= onectaQuotaWarning ? 1 : 0;
}

/// Texte de la notification du quota ; null tant que [pUsed] est sous le premier seuil.
({String title, String body})? onectaQuotaNotice(int pUsed, {String pLanguage = 'fr'}) {
  final vEnglish = pLanguage == 'en';
  final vLevel = onectaQuotaLevel(pUsed);
  if (vLevel == 0) {
    return null;
  }
  if (vLevel == 2) {
    final vLeft = OnectaBudget.commandStop - pUsed;

    if (vEnglish) {
      return (
        title: 'Onecta cloud: $pUsed requests out of ${OnectaBudget.limit}',
        body: vLeft > 0
            ? 'Only $vLeft requests left before commands stop until tomorrow (midnight UTC).'
            : 'Commands are stopped until tomorrow (midnight UTC).',
      );
    }

    return (
      title: 'Cloud Onecta : $pUsed requêtes sur ${OnectaBudget.limit}',
      body: vLeft > 0
          ? 'Plus que $vLeft requêtes avant l\'arrêt des commandes jusqu\'à demain (minuit UTC).'
          : 'Les commandes sont arrêtées jusqu\'à demain (minuit UTC).',
    );
  }

  if (vEnglish) {
    return (
      title: 'Onecta cloud: $pUsed requests out of ${OnectaBudget.limit}',
      body:
          'The daily limit is close. Readings stop at ${OnectaBudget.pollStop} and commands at '
          '${OnectaBudget.commandStop} until tomorrow (midnight UTC).',
    );
  }

  return (
    title: 'Cloud Onecta : $pUsed requêtes sur ${OnectaBudget.limit}',
    body:
        'La limite du jour approche. Les lectures s\'arrêtent à ${OnectaBudget.pollStop} et les '
        'commandes à ${OnectaBudget.commandStop} jusqu\'à demain (minuit UTC).',
  );
}
