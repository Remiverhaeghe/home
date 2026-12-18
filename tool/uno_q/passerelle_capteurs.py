#!/usr/bin/env python3
"""Passerelle de la maison : relève les thermo-hygromètres ThermoPro TP357 en continu et garde les
relevés, que l'appli Home reprend sur le Wi-Fi pour combler les trous laissés quand le téléphone est
loin des capteurs.

Pensée pour la partie Linux (Debian) d'une Arduino UNO Q, elle tourne sur toute machine Linux avec
Bluetooth. Une seule dépendance, `bleak`, pour le Bluetooth ; le reste vient de la bibliothèque
standard.

    python3 passerelle_capteurs.py --dossier ~/passerelle

Toutes les 5 minutes, elle cherche les capteurs dont le nom commence par TP357, se connecte à
chacun, attend une trame de mesure et la range dans une base SQLite. Elle sert ensuite, en HTTP et
au seul réseau privé, les relevés demandés par l'appli (`GET /releves?depuis=...`), avec un jeton.
Les relevés de plus de 60 jours sont oubliés.
"""

import argparse
import asyncio
import hmac
import ipaddress
import json
import logging
import logging.handlers
import os
import secrets
import socket
import sqlite3
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

PORT_PAR_DEFAUT = 8357
PORT_PC_PAR_DEFAUT = 8765
HEURE_ENVOI_PC = 21
TAILLE_JOURNAL = 1024 * 1024
INTERVALLE = timedelta(minutes=5)
DUREE_RECHERCHE = 10.0
ATTENTE_MESURE = 30.0
CONSERVATION = timedelta(days=60)
MAX_RELEVES = 20000

# Mêmes valeurs que lib/logic/tp357.dart dans l'appli
CARACTERISTIQUE_TRAMES = "00010203-0405-0607-0809-0a0b0c0d2b10"
ENTETE_MESURE = 0xC2

journal = logging.getLogger("passerelle")


def est_tp357(nom: str | None) -> bool:
    return bool(nom) and nom.upper().startswith("TP357")


def lire_trame(trame: bytes) -> tuple[float, float] | None:
    """Température et humidité d'une trame de mesure en direct, None pour toute autre trame.

    Octets 3 et 4 : température en dixièmes de degré, entier signé petit-boutiste ; octet 5 :
    humidité. Même décodage que `parseLiveFrame` dans l'appli.
    """
    if len(trame) < 6 or trame[0] != ENTETE_MESURE:
        return None
    brut = trame[3] | (trame[4] << 8)
    signe = brut - 0x10000 if brut >= 0x8000 else brut
    humidite = trame[5]
    if humidite > 100:
        return None
    return signe / 10, float(humidite)


def adresse_privee(adresse: str) -> bool:
    try:
        ip = ipaddress.ip_address(adresse)
    except ValueError:
        return False
    return ip.is_private or ip.is_loopback


class Releves:
    """Base SQLite des relevés, partagée entre la boucle Bluetooth et le serveur HTTP."""

    def __init__(self, chemin: Path):
        self._verrou = threading.Lock()
        self._base = sqlite3.connect(str(chemin), check_same_thread=False)
        with self._verrou:
            self._base.execute(
                "CREATE TABLE IF NOT EXISTS releves ("
                " capteur TEXT NOT NULL, moment TEXT NOT NULL, temp REAL NOT NULL,"
                " humidite REAL NOT NULL, PRIMARY KEY (capteur, moment))"
            )
            self._base.commit()

    def ajouter(self, capteur: str, moment: datetime, temp: float, humidite: float) -> None:
        with self._verrou:
            self._base.execute(
                "INSERT OR IGNORE INTO releves VALUES (?, ?, ?, ?)",
                (capteur, moment.replace(microsecond=0).isoformat(), temp, humidite),
            )
            self._base.commit()

    def depuis(self, debut: datetime) -> list[dict]:
        with self._verrou:
            lignes = self._base.execute(
                "SELECT capteur, moment, temp, humidite FROM releves WHERE moment > ?"
                " ORDER BY moment LIMIT ?",
                (debut.replace(microsecond=0).isoformat(), MAX_RELEVES),
            ).fetchall()
        return [
            {"sensor": capteur, "at": moment, "temp": temp, "humidity": humidite}
            for capteur, moment, temp, humidite in lignes
        ]

    def oublier_avant(self, limite: datetime) -> int:
        with self._verrou:
            curseur = self._base.execute(
                "DELETE FROM releves WHERE moment < ?", (limite.isoformat(),)
            )
            self._base.commit()
            return curseur.rowcount

    def etat(self) -> dict:
        with self._verrou:
            lignes = self._base.execute(
                "SELECT capteur, COUNT(*), MAX(moment) FROM releves GROUP BY capteur"
            ).fetchall()
        return {
            "version": 1,
            "capteurs": [
                {"sensor": capteur, "count": nombre, "last": dernier}
                for capteur, nombre, dernier in lignes
            ],
        }


def reponse_releves(releves: Releves, requete: str) -> tuple[int, dict]:
    """Code HTTP et corps JSON pour `GET /releves?depuis=AAAA-MM-JJTHH:MM:SS`."""
    parametres = parse_qs(urlparse(requete).query)
    texte = (parametres.get("depuis") or [""])[0]
    try:
        debut = datetime.fromisoformat(texte) if texte else datetime.now() - timedelta(days=7)
    except ValueError:
        return 400, {"erreur": "date « depuis » illisible"}
    return 200, {"version": 1, "source": "passerelle", "readings": releves.depuis(debut)}


def fabrique_gestionnaire(releves: Releves, jeton: str):
    class Gestionnaire(BaseHTTPRequestHandler):
        server_version = "PasserelleCapteurs"

        def _repondre(self, code: int, corps: dict) -> None:
            octets = json.dumps(corps, ensure_ascii=False).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(octets)))
            self.end_headers()
            self.wfile.write(octets)

        def do_GET(self) -> None:  # noqa: N802 (nom imposé par http.server)
            if not adresse_privee(self.client_address[0]):
                self._repondre(403, {"erreur": "réseau non autorisé"})
                return
            donne = self.headers.get("Authorization", "")
            if not hmac.compare_digest(donne.encode(), f"Bearer {jeton}".encode()):
                self._repondre(401, {"erreur": "jeton refusé"})
                return
            chemin = urlparse(self.path).path
            if chemin == "/releves":
                self._repondre(*reponse_releves(releves, self.path))
            elif chemin == "/etat":
                self._repondre(200, releves.etat())
            else:
                self._repondre(404, {"erreur": "inconnu"})

        def log_message(self, format: str, *args) -> None:  # noqa: A002
            journal.debug("%s %s", self.client_address[0], format % args)

    return Gestionnaire


async def lire_capteur(appareil, attente: float = ATTENTE_MESURE) -> tuple[float, float] | None:
    """Se connecte au capteur et attend une trame de mesure."""
    from bleak import BleakClient

    mesure: asyncio.Future = asyncio.get_running_loop().create_future()

    def recevoir(_, donnees: bytearray) -> None:
        valeur = lire_trame(bytes(donnees))
        if valeur is not None and not mesure.done():
            mesure.set_result(valeur)

    async with BleakClient(appareil, timeout=attente) as client:
        await client.start_notify(CARACTERISTIQUE_TRAMES, recevoir)
        try:
            return await asyncio.wait_for(mesure, attente)
        finally:
            try:
                await client.stop_notify(CARACTERISTIQUE_TRAMES)
            except Exception:  # noqa: BLE001 (déconnecté entre-temps)
                pass


async def tour(releves: Releves) -> None:
    from bleak import BleakScanner

    trouves = await BleakScanner.discover(timeout=DUREE_RECHERCHE)
    capteurs = [appareil for appareil in trouves if est_tp357(appareil.name)]
    journal.info("tour : %d capteur(s) entendu(s)", len(capteurs))
    for appareil in capteurs:
        try:
            valeur = await lire_capteur(appareil)
        except Exception as erreur:  # noqa: BLE001 (un capteur ne doit pas arrêter le tour)
            journal.info("%s : pas de mesure (%s)", appareil.name, type(erreur).__name__)
            continue
        if valeur is None:
            continue
        temp, humidite = valeur
        releves.ajouter(appareil.name, datetime.now(), temp, humidite)
        journal.info("%s : %.1f °C, %.0f %%", appareil.name, temp, humidite)
    oublies = releves.oublier_avant(datetime.now() - CONSERVATION)
    if oublies:
        journal.info("%d relevé(s) de plus de 60 jours oublié(s)", oublies)


def lire_pont_pc(dossier: Path) -> dict | None:
    """Réglage du PC de la maison (`pont-pc.json` du dossier : adresse, port, jeton du récepteur
    `recevoir_diagnostic.py`) ; None sans réglage ou pour une adresse hors du réseau privé."""
    fichier = dossier / "pont-pc.json"
    try:
        reglage = json.loads(fichier.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    adresse = str(reglage.get("host", "")).strip()
    jeton = str(reglage.get("token", "")).strip()
    port = reglage.get("port", PORT_PC_PAR_DEFAUT)
    if not adresse_privee(adresse) or len(jeton) < 8 or not isinstance(port, int):
        return None
    return {"host": adresse, "port": port, "token": jeton}


def deposer(pont: dict, nom: str, contenu: bytes, attente: float = 10) -> None:
    """Dépose un fichier sur le PC, dans le dossier `passerelle` du récepteur ; lève OSError."""
    requete = urllib.request.Request(
        f"http://{pont['host']}:{pont['port']}/depot?"
        + urllib.parse.urlencode({"appli": "passerelle", "nom": nom}),
        data=contenu,
        method="POST",
        headers={
            "Authorization": f"Bearer {pont['token']}",
            "Content-Type": "text/plain; charset=utf-8",
        },
    )
    with urllib.request.urlopen(requete, timeout=attente) as reponse:
        reponse.read()


def envoyer_journaux(dossier: Path, releves: Releves, jour: datetime) -> int:
    """Dépose le journal de la passerelle et l'état des capteurs sur le PC ; renvoie le nombre de
    fichiers déposés, 0 sans PC réglé. Le jeton n'est jamais écrit dans le journal."""
    pont = lire_pont_pc(dossier)
    if pont is None:
        return 0
    date = jour.strftime("%Y%m%d")
    fichiers = {
        f"passerelle-etat-{date}.json": json.dumps(releves.etat(), ensure_ascii=False).encode(),
    }
    journal = dossier / "journal.log"
    if journal.exists():
        octets = journal.read_bytes()
        fichiers[f"passerelle-journal-{date}.txt"] = octets[-TAILLE_JOURNAL:]
    deposes = 0
    for nom, contenu in fichiers.items():
        try:
            deposer(pont, nom, contenu)
            deposes += 1
        except (OSError, urllib.error.URLError) as erreur:
            logging.getLogger("passerelle").warning(
                "dépôt sur le PC impossible : %s", type(erreur).__name__
            )
            break
    logging.getLogger("passerelle").info("%d fichier(s) déposé(s) sur le PC", deposes)
    return deposes


def envoi_du_soir(dossier: Path, releves: Releves, heure: int = HEURE_ENVOI_PC) -> None:
    """Chaque jour à [heure] heures, dépose le journal sur le PC s'il est allumé."""
    dernier = None
    while True:
        maintenant = datetime.now()
        if maintenant.hour >= heure and dernier != maintenant.date():
            dernier = maintenant.date()
            try:
                envoyer_journaux(dossier, releves, maintenant)
            except Exception as erreur:  # noqa: BLE001 (l'envoi ne doit jamais arrêter la passerelle)
                journal.warning("envoi du soir impossible : %s", type(erreur).__name__)
        time.sleep(300)


async def boucle(releves: Releves) -> None:
    while True:
        debut = datetime.now()
        try:
            await tour(releves)
        except Exception as erreur:  # noqa: BLE001 (Bluetooth indisponible : on réessaie)
            journal.warning("tour impossible : %s", erreur)
        reste = INTERVALLE - (datetime.now() - debut)
        await asyncio.sleep(max(reste.total_seconds(), 30))


def adresse_locale() -> str:
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as essai:
        try:
            essai.connect(("192.168.1.1", 9))
            return essai.getsockname()[0]
        except OSError:
            return "127.0.0.1"


def lire_jeton(dossier: Path, donne: str | None) -> str:
    """Jeton donné, ou gardé dans le dossier, ou créé au premier lancement (lisible par soi seul)."""
    if donne:
        return donne
    fichier = dossier / "jeton.txt"
    if fichier.exists():
        return fichier.read_text(encoding="utf-8").strip()
    jeton = secrets.token_urlsafe(18)
    fichier.write_text(jeton, encoding="utf-8")
    os.chmod(fichier, 0o600)
    return jeton


def main() -> None:
    parseur = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parseur.add_argument("--dossier", type=Path, default=Path.home() / "passerelle")
    parseur.add_argument("--port", type=int, default=PORT_PAR_DEFAUT)
    parseur.add_argument("--jeton", default=os.environ.get("HOME_PASSERELLE_JETON"))
    options = parseur.parse_args()
    options.dossier.mkdir(parents=True, exist_ok=True)
    # Journal à l'écran (journalctl) et dans un fichier tournant, envoyé chaque soir au PC
    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(message)s",
        handlers=[
            logging.StreamHandler(),
            logging.handlers.RotatingFileHandler(
                options.dossier / "journal.log", maxBytes=TAILLE_JOURNAL, backupCount=2
            ),
        ],
    )
    jeton = lire_jeton(options.dossier, options.jeton)
    releves = Releves(options.dossier / "releves.sqlite")
    serveur = ThreadingHTTPServer(("0.0.0.0", options.port), fabrique_gestionnaire(releves, jeton))
    threading.Thread(target=serveur.serve_forever, daemon=True).start()
    threading.Thread(target=envoi_du_soir, args=(options.dossier, releves), daemon=True).start()
    print(f"Passerelle prête : adresse {adresse_locale()}, port {options.port}")
    print(f"Jeton à saisir dans Home : {jeton}")
    asyncio.run(boucle(releves))


if __name__ == "__main__":
    main()
