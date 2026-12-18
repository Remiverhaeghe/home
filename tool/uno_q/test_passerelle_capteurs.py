"""Tests de la passerelle sans Bluetooth : décodage, base, réponses HTTP."""

import json
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from datetime import datetime, timedelta
from http.server import ThreadingHTTPServer
from pathlib import Path

import passerelle_capteurs as p


class DecodageTest(unittest.TestCase):
    def test_trame_de_mesure(self):
        # 21,5 °C (0x00d7) et 48 %
        self.assertEqual(p.lire_trame(bytes([0xC2, 0, 0, 0xD7, 0x00, 48, 0])), (21.5, 48.0))

    def test_temperature_negative(self):
        # -2,5 °C : 0xffe7
        self.assertEqual(p.lire_trame(bytes([0xC2, 0, 0, 0xE7, 0xFF, 80])), (-2.5, 80.0))

    def test_autres_trames_ignorees(self):
        self.assertIsNone(p.lire_trame(bytes([0xCC, 0, 0, 0xD7, 0x00, 48])))
        self.assertIsNone(p.lire_trame(bytes([0xC2, 0, 0])))
        self.assertIsNone(p.lire_trame(bytes([0xC2, 0, 0, 0xD7, 0x00, 101])))

    def test_noms(self):
        self.assertTrue(p.est_tp357("TP357S (B5D0)"))
        self.assertFalse(p.est_tp357("Mi Band"))
        self.assertFalse(p.est_tp357(None))


class BaseTest(unittest.TestCase):
    def setUp(self):
        self.dossier = tempfile.TemporaryDirectory()
        self.releves = p.Releves(Path(self.dossier.name) / "r.sqlite")

    def tearDown(self):
        self.dossier.cleanup()

    def test_depuis_sans_doublon_et_oubli(self):
        moment = datetime(2026, 12, 17, 10, 0)
        self.releves.ajouter("A", moment, 20.0, 50.0)
        self.releves.ajouter("A", moment, 21.0, 51.0)
        self.releves.ajouter("A", moment + timedelta(minutes=5), 20.5, 50.0)
        self.assertEqual(len(self.releves.depuis(moment - timedelta(minutes=1))), 2)
        self.assertEqual(len(self.releves.depuis(moment)), 1)
        self.assertEqual(self.releves.oublier_avant(moment + timedelta(minutes=1)), 1)
        self.assertEqual(self.releves.etat()["capteurs"][0]["count"], 1)

    def test_reponse_releves(self):
        self.releves.ajouter("A", datetime(2026, 12, 17, 10, 0), 20.0, 50.0)
        code, corps = p.reponse_releves(self.releves, "/releves?depuis=2026-12-17T09:00:00")
        self.assertEqual(code, 200)
        self.assertEqual(
            corps["readings"],
            [{"sensor": "A", "at": "2026-12-17T10:00:00", "temp": 20.0, "humidity": 50.0}],
        )
        self.assertEqual(p.reponse_releves(self.releves, "/releves?depuis=hier")[0], 400)


class ServeurTest(unittest.TestCase):
    def setUp(self):
        self.dossier = tempfile.TemporaryDirectory()
        releves = p.Releves(Path(self.dossier.name) / "r.sqlite")
        releves.ajouter("A", datetime(2026, 12, 17, 10, 0), 20.0, 50.0)
        self.serveur = ThreadingHTTPServer(
            ("127.0.0.1", 0), p.fabrique_gestionnaire(releves, "jeton-de-test")
        )
        threading.Thread(target=self.serveur.serve_forever, daemon=True).start()
        self.base = f"http://127.0.0.1:{self.serveur.server_address[1]}"

    def tearDown(self):
        self.serveur.shutdown()
        self.serveur.server_close()
        self.dossier.cleanup()

    def _get(self, chemin, jeton="jeton-de-test"):
        requete = urllib.request.Request(
            self.base + chemin, headers={"Authorization": f"Bearer {jeton}"}
        )
        with urllib.request.urlopen(requete, timeout=5) as reponse:
            return reponse.status, json.loads(reponse.read())

    def test_releves_avec_jeton(self):
        code, corps = self._get("/releves?depuis=2026-12-17T00:00:00")
        self.assertEqual(code, 200)
        self.assertEqual(len(corps["readings"]), 1)

    def test_mauvais_jeton(self):
        with self.assertRaises(urllib.error.HTTPError) as erreur:
            self._get("/releves", jeton="faux")
        self.assertEqual(erreur.exception.code, 401)

    def test_jeton_garde(self):
        with tempfile.TemporaryDirectory() as dossier:
            premier = p.lire_jeton(Path(dossier), None)
            self.assertEqual(p.lire_jeton(Path(dossier), None), premier)
            self.assertEqual(p.lire_jeton(Path(dossier), "donne"), "donne")


if __name__ == "__main__":
    unittest.main()
