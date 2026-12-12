"""Test de mutation léger pour `lib/logic/`, lancé à la main.

Pour chaque fichier, remplace un opérateur à la fois, lance le test du même nom et note si
le test s'en est aperçu. Une mutation qui survit montre une règle que les tests ne gardent pas.
Usage : python3 tool/mutations.py lib/logic/heat_up.dart [--max 30]
"""

import argparse
import re
import subprocess
import sys
from pathlib import Path

# Permutations simples : chacune change le sens d'une comparaison ou d'une condition.
REMPLACEMENTS = [
    (">=", "<"),
    ("<=", ">"),
    (" > ", " <= "),
    (" < ", " >= "),
    ("==", "!="),
    ("&&", "||"),
    ("true", "false"),
]


def candidates(pSource: str) -> list[tuple[int, str, str]]:
    """Positions où une mutation est possible, hors commentaires et textes."""
    vFound = []
    vOffset = 0
    for vLine in pSource.splitlines(keepends=True):
        vCode = vLine.split("//", 1)[0]
        if "'" not in vCode and '"' not in vCode:
            for vOld, vNew in REMPLACEMENTS:
                for vMatch in re.finditer(re.escape(vOld), vCode):
                    vFound.append((vOffset + vMatch.start(), vOld, vNew))
        vOffset += len(vLine)

    return vFound


def mutate(pSource: str, pCandidate: tuple[int, str, str]) -> str:
    vPos, vOld, vNew = pCandidate

    return pSource[:vPos] + vNew + pSource[vPos + len(vOld) :]


def test_path(pFile: Path) -> Path:
    return Path("test/logic") / f"{pFile.stem}_test.dart"


def passes(pTest: Path) -> bool:
    vResult = subprocess.run(
        ["flutter", "test", str(pTest)], capture_output=True, text=True, check=False
    )

    return vResult.returncode == 0


def main() -> int:
    vParser = argparse.ArgumentParser()
    vParser.add_argument("file")
    vParser.add_argument("--max", type=int, default=30)
    vArgs = vParser.parse_args()
    vFile = Path(vArgs.file)
    vTest = test_path(vFile)
    if not vTest.exists():
        print(f"Pas de test {vTest} : rien à muter.")

        return 1
    vOriginal = vFile.read_text(encoding="utf-8")
    if not passes(vTest):
        print("Le test échoue avant toute mutation.")

        return 1
    vSurvivors = []
    vTried = candidates(vOriginal)[: vArgs.max]
    try:
        for vCandidate in vTried:
            vFile.write_text(mutate(vOriginal, vCandidate), encoding="utf-8")
            if passes(vTest):
                vLine = vOriginal.count("\n", 0, vCandidate[0]) + 1
                vSurvivors.append((vLine, vCandidate[1], vCandidate[2]))
    finally:
        vFile.write_text(vOriginal, encoding="utf-8")
    print(f"{len(vTried) - len(vSurvivors)} mutations repérées sur {len(vTried)}.")
    for vLine, vOld, vNew in vSurvivors:
        print(f"  survivante, ligne {vLine} : « {vOld.strip()} » → « {vNew.strip()} »")

    return 0


if __name__ == "__main__":
    sys.exit(main())
