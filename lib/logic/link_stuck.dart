/// Détection d'une liaison Bluetooth bloquée, relevée dans les journaux du 5 au 12 décembre : pendant
/// des heures, chaque connexion lancée par le service d'arrière-plan finit en délai dépassé sans
/// qu'aucun état de connexion (ni « connecting ») ne soit jamais remonté, et l'écoute des annonces
/// n'entend aucun capteur. Appli ouverte, tout repart. Les tours qui réussissent, eux, remontent
/// toujours des états de connexion.
library;

/// Nombre de tours bloqués d'affilée avant de remettre la liaison à zéro. Un seul tour muet peut
/// venir de capteurs éteints ou loin : deux de suite sans le moindre état de connexion, non.
const stuckRoundsBeforeReset = 2;

/// Le tour ressemble à une liaison bloquée : aucun des capteurs attendus n'a répondu et aucune
/// connexion n'a donné le moindre état (connexion en cours, établie, perdue ou en erreur).
bool tourLooksStuck({
  required int pExpected,
  required int pMissed,
  required int pConnectionEvents,
}) => pExpected > 0 && pMissed >= pExpected && pConnectionEvents == 0;

/// Une ligne de suivi de connexion compte comme un état remonté par le Bluetooth ; « connexion
/// lancée », écrite par l'appli avant l'appel, n'en est pas un.
bool isConnectionEvent(String pTraceStep) =>
    pTraceStep.startsWith('connexion : ') || pTraceStep.startsWith('connexion en erreur');
