#!/usr/bin/env python3
"""Récepteur de rapports déposés par une appli du téléphone sur le réseau de la maison.

Il écoute un port, n'accepte que les machines du réseau privé, exige un jeton et range chaque
fichier dans <dossier>/<appli>/. Dans l'autre sens, les fichiers déposés dans
<dossier>/<appli>/a-envoyer/ peuvent être récupérés par l'appli (liste puis fichier) ; un fichier
que l'appli dit rangé passe dans <dossier>/<appli>/historique/AAAA-MM-JJ/ sans rien écraser.
Aucune dépendance : la bibliothèque standard suffit.

    python3 tool/recevoir_diagnostic.py --dossier ~/diagnostics

Le jeton s'affiche au lancement (ou se donne avec --jeton ou HOME_JETON) ; l'adresse et le port
à saisir dans l'appli aussi.
"""

import argparse
import hmac
import ipaddress
import json
import os
import re
import secrets
import socket
import sys
from datetime import date
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

PORT_PAR_DEFAUT = 8765
TAILLE_MAX = 25 * 1024 * 1024
NOM_SUR = re.compile(r"[^A-Za-z0-9._-]")


def nom_sur(valeur: str, defaut: str) -> str:
    """Nom de fichier ou de dossier sans chemin ni caractère spécial."""
    propre = NOM_SUR.sub("_", valeur).lstrip(".")[:80]
    return propre or defaut


def adresse_privee(adresse: str) -> bool:
    try:
        ip = ipaddress.ip_address(adresse)
    except ValueError:
        return False
    return ip.is_private or ip.is_loopback


BOITE = "a-envoyer"


def fichiers_a_envoyer(dossier: Path, appli: str) -> list[Path]:
    """Fichiers du PC que l'appli peut récupérer : ceux de <dossier>/<appli>/a-envoyer/, sous-dossiers
    compris. Un fichier ou un dossier caché, un lien symbolique et un fichier trop gros sont ignorés."""
    boite = dossier / appli / BOITE
    if not boite.is_dir():
        return []
    trouves = []
    for chemin in boite.rglob("*"):
        relatif = chemin.relative_to(boite)
        if any(partie.startswith(".") for partie in relatif.parts):
            continue
        if chemin.is_symlink() or not chemin.is_file():
            continue
        if chemin.stat().st_size > TAILLE_MAX:
            continue
        trouves.append(chemin)
    return sorted(trouves)


def nom_dans_boite(dossier: Path, appli: str, chemin: Path) -> str:
    """Nom que l'appli voit : le chemin dans la boîte, avec des « / »."""
    return chemin.relative_to(dossier / appli / BOITE).as_posix()


HISTORIQUE = "historique"


def archiver_fichier(dossier: Path, appli: str, nom: str, jour: date) -> Path | None:
    """Passe un fichier de la boîte dans <appli>/historique/<jour>/ et rend sa nouvelle place.

    Seul un fichier de la liste de la boîte peut bouger (aucun chemin ne passe) ; un fichier du même
    nom déjà dans l'historique n'est jamais écrasé : le suivant prend « (2) », « (3) »…
    """
    trouve = next(
        (f for f in fichiers_a_envoyer(dossier, appli) if nom_dans_boite(dossier, appli, f) == nom),
        None,
    )
    if trouve is None:
        return None
    sous_dossier = trouve.parent.relative_to(dossier / appli / BOITE)
    cible = dossier / appli / HISTORIQUE / jour.isoformat() / sous_dossier
    cible.mkdir(parents=True, exist_ok=True)
    destination = cible / trouve.name
    rang = 2
    while destination.exists():
        destination = cible / f"{trouve.stem} ({rang}){trouve.suffix}"
        rang += 1
    os.replace(trouve, destination)
    return destination


def fabrique_gestionnaire(dossier: Path, jeton: str):
    class Gestionnaire(BaseHTTPRequestHandler):
        server_version = "RecepteurDiagnostic"

        def _repondre(self, code: int, texte: str = "") -> None:
            corps = texte.encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(corps)))
            self.end_headers()
            self.wfile.write(corps)

        def _autorise(self) -> bool:
            """Machine du réseau privé et bon jeton ; sinon la réponse d'erreur est déjà partie."""
            if not adresse_privee(self.client_address[0]):
                self._repondre(403, "réseau non autorisé")
                return False
            donne = self.headers.get("Authorization", "")
            attendu = f"Bearer {jeton}"
            if not hmac.compare_digest(donne.encode(), attendu.encode()):
                self._repondre(401, "jeton refusé")
                return False
            return True

        def do_GET(self) -> None:  # noqa: N802 (nom imposé par http.server)
            if not self._autorise():
                return
            adresse = urlparse(self.path)
            requete = parse_qs(adresse.query)
            appli = nom_sur(requete.get("appli", ["appli"])[0], "appli")
            fichiers = fichiers_a_envoyer(dossier, appli)
            if adresse.path == "/boite":
                liste = [
                    {"nom": nom_dans_boite(dossier, appli, f), "taille": f.stat().st_size}
                    for f in fichiers
                ]
                corps = json.dumps(liste).encode("utf-8")
                self.send_response(200)
                self.send_header("Content-Type", "application/json; charset=utf-8")
                self.send_header("Content-Length", str(len(corps)))
                self.end_headers()
                self.wfile.write(corps)
                return
            if adresse.path == "/boite/fichier":
                # Le nom demandé doit être celui d'un fichier de la liste : aucun autre chemin ne passe
                nom = requete.get("nom", [""])[0]
                trouve = next(
                    (f for f in fichiers if nom_dans_boite(dossier, appli, f) == nom), None
                )
                if trouve is None:
                    self._repondre(404, "fichier inconnu")
                    return
                corps = trouve.read_bytes()
                self.send_response(200)
                self.send_header("Content-Type", "application/octet-stream")
                self.send_header("Content-Length", str(len(corps)))
                self.end_headers()
                self.wfile.write(corps)
                print(f"envoyé : {appli}/{nom} ({len(corps)} octets)", flush=True)
                return
            self._repondre(404, "chemin inconnu")

        def do_POST(self) -> None:  # noqa: N802 (nom imposé par http.server)
            if not self._autorise():
                return
            adresse = urlparse(self.path)
            if adresse.path == "/boite/traite":
                requete = parse_qs(adresse.query)
                appli = nom_sur(requete.get("appli", ["appli"])[0], "appli")
                nom = requete.get("nom", [""])[0]
                if archiver_fichier(dossier, appli, nom, date.today()) is None:
                    self._repondre(404, "fichier inconnu")
                    return
                print(f"rangé : {appli}/{nom}", flush=True)
                self._repondre(200, "ok")
                return
            if adresse.path != "/depot":
                self._repondre(404, "chemin inconnu")
                return
            try:
                taille = int(self.headers.get("Content-Length", "0"))
            except ValueError:
                taille = -1
            if taille <= 0 or taille > TAILLE_MAX:
                self._repondre(413, "taille refusée")
                return
            requete = parse_qs(adresse.query)
            appli = nom_sur(requete.get("appli", ["appli"])[0], "appli")
            nom = nom_sur(requete.get("nom", ["rapport.txt"])[0], "rapport.txt")
            cible = dossier / appli
            cible.mkdir(parents=True, exist_ok=True)
            temporaire = cible / f".{nom}.tmp"
            temporaire.write_bytes(self.rfile.read(taille))
            os.replace(temporaire, cible / nom)
            print(f"reçu : {appli}/{nom} ({taille} octets)", flush=True)
            self._repondre(200, "ok")

        def log_message(self, *_args) -> None:
            """Le journal par défaut montrerait le chemin complet : on écrit nous-mêmes."""

    return Gestionnaire


def adresse_locale() -> str:
    """Adresse de cette machine sur le réseau de la maison, sans rien envoyer."""
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as prise:
        try:
            prise.connect(("10.255.255.255", 1))
            return prise.getsockname()[0]
        except OSError:
            return "127.0.0.1"


def main() -> int:
    lecteur = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    lecteur.add_argument(
        "--dossier", default="diagnostics", help="où ranger les fichiers reçus"
    )
    lecteur.add_argument("--port", type=int, default=PORT_PAR_DEFAUT)
    lecteur.add_argument("--jeton", default=os.environ.get("HOME_JETON"))
    args = lecteur.parse_args()
    jeton = args.jeton or secrets.token_urlsafe(9)
    if len(jeton) < 8:
        print("Le jeton doit faire au moins 8 caractères.", file=sys.stderr)
        return 2
    dossier = Path(args.dossier).expanduser().resolve()
    dossier.mkdir(parents=True, exist_ok=True)
    serveur = ThreadingHTTPServer(
        ("0.0.0.0", args.port), fabrique_gestionnaire(dossier, jeton)
    )
    print(f"Adresse : {adresse_locale()}  Port : {args.port}  Jeton : {jeton}")
    print(f"Les fichiers sont rangés dans {dossier}. Ctrl+C pour arrêter.", flush=True)
    try:
        serveur.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
