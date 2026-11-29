#!/usr/bin/env python3
"""Chiffres du projet pour la fiche du portfolio : tout se recompte dans le dépôt, rien n'est saisi à la main."""

import json
import re
from pathlib import Path

RACINE = Path(__file__).resolve().parent.parent
TEST = re.compile(r"^\s*(?:testWidgets|test)\(", re.MULTILINE)


def fichiers(dossier, motif="*.dart", exclus=()):
    return [
        chemin
        for chemin in (RACINE / dossier).rglob(motif)
        if not any(part in chemin.parts for part in exclus)
    ]


def compter():
    """Dictionnaire des chiffres recomptés."""
    sources = fichiers("lib", exclus=("gen",))
    tests = fichiers("test", "*_test.dart")
    textes = json.loads((RACINE / "lib/l10n/app_fr.arb").read_text(encoding="utf-8"))
    seuil = re.search(r"vMin=(\d+)", (RACINE / ".github/workflows/ci.yml").read_text())
    return {
        "fichiers_dart": len(sources),
        "lignes_dart": sum(len(f.read_text(encoding="utf-8").splitlines()) for f in sources),
        "regles": len(list((RACINE / "lib/logic").glob("*.dart"))),
        "fichiers_de_test": len(tests),
        "tests": sum(len(TEST.findall(f.read_text(encoding="utf-8"))) for f in tests),
        "textes": len([cle for cle in textes if not cle.startswith("@")]),
        "seuil_couverture_regles": int(seuil.group(1)) if seuil else None,
    }


if __name__ == "__main__":
    for nom, valeur in compter().items():
        print(f"{nom}: {valeur}")
