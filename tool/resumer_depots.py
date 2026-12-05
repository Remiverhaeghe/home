#!/usr/bin/env python3
"""Résume ce que « Tout envoyer au PC » a déposé : relevés par capteur, erreurs récentes, trames TP357.

    python3 tool/resumer_depots.py ~/diagnostics/home

Pour chaque genre de fichier, seul le plus récent est lu. Aucune dépendance.
"""

import json
import sys
from collections import Counter
from pathlib import Path

LIGNES_JOURNAL = 12


def dernier(dossier: Path, prefixe: str) -> Path | None:
    """Fichier le plus récent dont le nom commence par prefixe (la date est dans le nom)."""
    trouves = sorted(dossier.glob(f"{prefixe}*"))
    return trouves[-1] if trouves else None


def fin(chemin: Path, nombre: int = LIGNES_JOURNAL) -> list[str]:
    lignes = chemin.read_text(encoding="utf-8", errors="replace").splitlines()
    return lignes[-nombre:]


def releves(contenu: str) -> list[str]:
    """Une ligne par capteur : nombre de relevés, premier et dernier jour."""
    try:
        capteurs = json.loads(contenu).get("sensors", [])
    except (json.JSONDecodeError, AttributeError):
        return ["fichier d'échange illisible"]
    lignes = []
    for capteur in capteurs:
        dates = sorted(r["at"] for r in capteur.get("readings", []) if "at" in r)
        if dates:
            lignes.append(
                f"{capteur.get('name', '?')} : {len(dates)} relevés, "
                f"du {dates[0][:10]} au {dates[-1][:10]}"
            )
        else:
            lignes.append(f"{capteur.get('name', '?')} : aucun relevé")
    return lignes or ["aucun capteur"]


def sauvegarde(contenu: str) -> list[str]:
    """Fichiers de données présents dans la sauvegarde, avec leur taille."""
    try:
        racine = json.loads(contenu)
        fichiers = racine["files"]
    except (json.JSONDecodeError, KeyError, TypeError):
        return ["sauvegarde illisible"]
    lignes = [f"créée le {racine.get('createdAt', '?')}"]
    lignes += [f"{nom} : {len(texte)} caractères" for nom, texte in sorted(fichiers.items())]
    return lignes


def trames(contenu: str) -> list[str]:
    """Nombre de trames TP357 et répartition par octet d'opération."""
    entete, corps = [], []
    for ligne in contenu.splitlines():
        (entete if " : " in ligne else corps).append(ligne)
    operations = Counter(ligne.split()[0] for ligne in corps if ligne.strip())
    repartition = ", ".join(f"{op} ×{nb}" for op, nb in sorted(operations.items()))
    return entete + [f"opérations : {repartition or 'aucune'}"]


def resume(dossier: Path) -> str:
    sections = []

    def ajouter(titre: str, lignes: list[str]) -> None:
        sections.append("\n".join([f"== {titre}"] + [f"   {ligne}" for ligne in lignes]))

    if rapport := dernier(dossier, "home-rapport-"):
        ajouter(f"Rapport ({rapport.name})", fin(rapport, 20))
    if capteurs := dernier(dossier, "home-capteurs-"):
        ajouter(f"Relevés ({capteurs.name})", releves(capteurs.read_text(encoding="utf-8")))
    if sauve := dernier(dossier, "home-sauvegarde-"):
        ajouter(f"Sauvegarde ({sauve.name})", sauvegarde(sauve.read_text(encoding="utf-8")))
    for prefixe, titre in (
        ("journal-erreurs-", "Erreurs"),
        ("journal-detail-", "Journal détaillé"),
        ("journal-reglages-", "Réglages changés"),
        ("historique-alertes-", "Alertes"),
        ("temps-reponse-", "Temps de réponse"),
    ):
        if journal := dernier(dossier, prefixe):
            ajouter(f"{titre} ({journal.name}), fin du fichier", fin(journal))
    if brutes := dernier(dossier, "home-tp357-"):
        ajouter(f"Trames TP357 ({brutes.name})", trames(brutes.read_text(encoding="utf-8")))

    return "\n\n".join(sections) if sections else "Aucun dépôt trouvé."


def main() -> int:
    if len(sys.argv) != 2 or not Path(sys.argv[1]).is_dir():
        print("Usage : resumer_depots.py <dossier du récepteur>/home", file=sys.stderr)
        return 2
    print(resume(Path(sys.argv[1])))
    return 0


if __name__ == "__main__":
    sys.exit(main())
