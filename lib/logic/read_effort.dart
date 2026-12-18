/// Effort de lecture d'un capteur selon ses tours manqués d'affilée : un capteur qui répond est lu
/// avec toute la patience voulue, un capteur muet depuis plusieurs tours ne mérite qu'un essai
/// court, mais pas plus court que la plus longue connexion vue (35 s) : un capteur lent doit pouvoir
/// revenir. Ça évite 240 s de connexion tous les 5 minutes pour rien (batterie, collisions avec
/// l'appli) tout en le reprenant dès qu'il répond.
library;

/// Tours manqués d'affilée à partir desquels l'effort est réduit.
const reducedEffortAfter = 3;

class ReadEffort {
  const ReadEffort({required this.tries, required this.wait, required this.quickRetry});

  final int tries;
  final Duration wait;

  /// Reprise rapide en fin de tour permise.
  final bool quickRetry;
}

/// Effort pour un capteur qui a [pMisses] tours manqués d'affilée.
ReadEffort readEffort(int pMisses) => pMisses >= reducedEffortAfter
    ? const ReadEffort(tries: 1, wait: Duration(seconds: 35), quickRetry: false)
    : const ReadEffort(tries: 2, wait: Duration(seconds: 30), quickRetry: true);

/// Capteurs à essayer dans ce tour, par rang. Quand le tour précédent n'a lu aucun capteur et que
/// l'écoute n'en entend aucun ([pHeard] à 0), le téléphone est sans doute loin de la maison : un
/// seul capteur est essayé, à tour de rôle selon [pRound], au lieu de tous (vu le 17 décembre 2026 :
/// quatre connexions vaines de 35 s toutes les 5 minutes pendant dix heures). Dès qu'il répond, le
/// tour suivant les reprend tous. Sans écoute ([pHeard] null), rien n'est retranché.
List<int> ranksToTry(
  int pCount, {
  required bool pAllMissedBefore,
  required int? pHeard,
  required int pRound,
}) {
  if (pCount == 0) {
    return const [];
  }
  if (pAllMissedBefore && pHeard == 0) {
    return [pRound % pCount];
  }

  return [for (var vRank = 0; vRank < pCount; vRank++) vRank];
}
