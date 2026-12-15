/// Un seul accès Bluetooth à la fois : quand l'appli lit l'historique d'un capteur ou lance un
/// relevé de diagnostic, le service d'arrière-plan saute son tour au lieu de se connecter au même
/// capteur. Deux connexions simultanées font recommencer la réponse du capteur.
library;

/// Temps pendant lequel une marque reste valable sans être renouvelée : l'écran la renouvelle à
/// chaque trame reçue, donc une marque ancienne vient d'un écran fermé sans l'avoir retirée.
const bluetoothLockFresh = Duration(minutes: 2);

/// Vrai quand [pMark] (dernier signe de vie de l'écran) est assez récente à [pNow].
bool bluetoothLockHeld(DateTime? pMark, DateTime pNow) =>
    pMark != null && !pNow.isBefore(pMark) && pNow.difference(pMark) < bluetoothLockFresh;

/// Durée au-delà de laquelle la marque d'un tour de relevé en arrière-plan est périmée : un tour
/// dure une à deux minutes ; plus vieille, elle vient d'un tour arrêté sans l'avoir retirée.
const roundLockFresh = Duration(minutes: 4);

/// Attente maximale de l'actualisation à l'ouverture de l'appli pendant qu'un tour se termine.
const roundWaitMax = Duration(seconds: 150);

/// Vrai quand un tour de relevé en arrière-plan a commencé à [pMark] et tourne sans doute encore.
bool roundLockHeld(DateTime? pMark, DateTime pNow) =>
    pMark != null && !pNow.isBefore(pMark) && pNow.difference(pMark) < roundLockFresh;
