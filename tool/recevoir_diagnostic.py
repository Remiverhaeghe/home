#!/usr/bin/env python3
"""Récepteur de rapports déposés par une appli du téléphone sur le réseau de la maison.

Il écoute un port, n'accepte que les machines du réseau privé, exige un jeton et range chaque
fichier dans <dossier>/<appli>/. Aucune dépendance : la bibliothèque standard suffit.

    python3 tool/recevoir_diagnostic.py --dossier ~/diagnostics

Le jeton s'affiche au lancement (ou se donne avec --jeton ou HOME_JETON) ; l'adresse et le port
à saisir dans l'appli aussi.
"""

import argparse
import hmac
import ipaddress
import os
import re
import secrets
import socket
import sys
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

        def do_POST(self) -> None:  # noqa: N802 (nom imposé par http.server)
            if not adresse_privee(self.client_address[0]):
                self._repondre(403, "réseau non autorisé")
                return
            donne = self.headers.get("Authorization", "")
            attendu = f"Bearer {jeton}"
            if not hmac.compare_digest(donne.encode(), attendu.encode()):
                self._repondre(401, "jeton refusé")
                return
            adresse = urlparse(self.path)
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
