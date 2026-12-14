"""Affiche la couverture de chaque dossier de `lib/` d'après `coverage/lcov.info`."""

import sys
from pathlib import Path


def couverture_par_dossier(pTexte):
    """Rend {dossier: (lignes couvertes, lignes trouvées)} d'un fichier lcov."""
    rDossiers = {}
    vDossier = None
    for vLigne in pTexte.splitlines():
        if vLigne.startswith("SF:"):
            vParties = vLigne[3:].replace("\\", "/").split("/")
            vDossier = "/".join(vParties[:2]) if len(vParties) > 2 else None
        elif vLigne.startswith("DA:") and vDossier:
            vCompte = vLigne[3:].split(",")
            vCouvertes, vTrouvees = rDossiers.get(vDossier, (0, 0))
            rDossiers[vDossier] = (
                vCouvertes + (1 if int(vCompte[1]) > 0 else 0),
                vTrouvees + 1,
            )

    return rDossiers


def pourcentage(pCouvertes, pTrouvees):
    """Pourcentage de lignes couvertes, 100 quand il n'y a aucune ligne."""
    return 100.0 * pCouvertes / pTrouvees if pTrouvees else 100.0


def tableau(pDossiers):
    """Lignes de texte, du dossier le moins couvert au plus couvert."""
    vTries = sorted(pDossiers.items(), key=lambda pItem: pourcentage(*pItem[1]))

    return [
        f"{vNom:<24} {pourcentage(vCouvertes, vTrouvees):5.1f} %"
        f" ({vCouvertes}/{vTrouvees})"
        for vNom, (vCouvertes, vTrouvees) in vTries
    ]


def main():
    vChemin = Path(sys.argv[1] if len(sys.argv) > 1 else "coverage/lcov.info")
    for vLigne in tableau(couverture_par_dossier(vChemin.read_text(encoding="utf-8"))):
        print(vLigne)

    return 0


if __name__ == "__main__":
    sys.exit(main())
