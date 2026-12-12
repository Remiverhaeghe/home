"""Échoue quand un fichier de code dépasse la taille permise (1000 lignes par défaut)."""

import sys
from pathlib import Path

LIMITE = 1000
DOSSIERS = ("lib", "test", "tool")
SUFFIXES = {".dart", ".py", ".kt"}
IGNORES = ("lib/l10n/gen/",)


def trop_longs(pRacine, pLimite=LIMITE):
    """Fichiers de code de plus de `pLimite` lignes, du plus long au plus court."""
    rLongs = []
    for vDossier in DOSSIERS:
        for vFichier in Path(pRacine, vDossier).rglob("*"):
            vChemin = vFichier.relative_to(pRacine).as_posix()
            if vFichier.suffix not in SUFFIXES or vChemin.startswith(IGNORES):
                continue
            vLignes = len(vFichier.read_text(encoding="utf-8").splitlines())
            if vLignes > pLimite:
                rLongs.append((vLignes, vChemin))

    return sorted(rLongs, reverse=True)


def main():
    vLongs = trop_longs(Path(__file__).resolve().parent.parent)
    for vLignes, vChemin in vLongs:
        print(f"{vChemin} : {vLignes} lignes (limite {LIMITE})")

    return 1 if vLongs else 0


if __name__ == "__main__":
    sys.exit(main())
