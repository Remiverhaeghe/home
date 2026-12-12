/// Rappel de contrôle de la clé de récupération de l'archive chiffrée : une clé qu'on n'a jamais
/// essayée peut être fausse ou perdue sans qu'on le sache.
library;

/// Jours après lesquels le contrôle de la clé est à refaire.
const archiveKeyCheckDays = 90;

/// Vrai quand la clé n'a jamais été vérifiée ou qu'elle l'a été il y a plus de [pDays] jours.
bool archiveKeyCheckDue(DateTime? pChecked, DateTime pNow, {int pDays = archiveKeyCheckDays}) =>
    pChecked == null || pNow.difference(pChecked).inDays >= pDays;
