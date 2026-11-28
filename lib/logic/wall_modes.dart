/// Réglages de l'affichage mural qui ne dépendent pas de l'écran : mode nuit et rotation des
/// pièces quand elles ne tiennent pas toutes sur la tablette.
library;

/// Le mode nuit commence à 22 h et finit à 6 h : l'écran s'assombrit pour ne pas éclairer la pièce.
const wallNightStartHour = 22;
const wallNightEndHour = 6;

/// Nombre de tuiles montrées à la fois ; au-delà, l'écran tourne d'une page à l'autre.
const wallPerPage = 6;

/// Durée d'une page avant de passer à la suivante.
const wallPageSeconds = 30;

bool isWallNight(DateTime pNow) => pNow.hour >= wallNightStartHour || pNow.hour < wallNightEndHour;

/// Nombre de pages pour [pCount] tuiles, au moins une.
int wallPageCount(int pCount, {int pPerPage = wallPerPage}) =>
    pCount <= pPerPage ? 1 : (pCount + pPerPage - 1) ~/ pPerPage;

/// Page à montrer à l'instant [pNow] : elle change toutes les [wallPageSeconds] secondes (le rythme de rafraîchissement de l'écran), sans état
/// à garder, donc sans dérive si l'écran se redessine.
int wallPageAt(int pCount, DateTime pNow, {int pPerPage = wallPerPage}) {
  final vPages = wallPageCount(pCount, pPerPage: pPerPage);

  return vPages == 1 ? 0 : (pNow.millisecondsSinceEpoch ~/ (wallPageSeconds * 1000)) % vPages;
}

/// Les tuiles de la page [pPage] (à partir de 0).
List<T> wallPage<T>(List<T> pItems, int pPage, {int pPerPage = wallPerPage}) =>
    pItems.skip(pPage * pPerPage).take(pPerPage).toList();
