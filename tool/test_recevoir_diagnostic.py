import json
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer
from pathlib import Path

from datetime import date

from recevoir_diagnostic import (
    adresse_privee,
    archiver_fichier,
    fabrique_gestionnaire,
    fichiers_a_envoyer,
)

JETON = "jeton-de-test"


def demande(pPort: int, pChemin: str, pJeton: str = JETON, pMethode: str = "GET"):
    requete = urllib.request.Request(f"http://127.0.0.1:{pPort}{pChemin}", method=pMethode)
    if pJeton:
        requete.add_header("Authorization", f"Bearer {pJeton}")
    return urllib.request.urlopen(requete, timeout=5)


class BoiteTest(unittest.TestCase):
    def setUp(self):
        self.racine = tempfile.TemporaryDirectory()
        self.dossier = Path(self.racine.name)
        boite = self.dossier / "jalon" / "a-envoyer"
        boite.mkdir(parents=True)
        (boite / "releve mars.csv").write_text("a;b\n", encoding="utf-8")
        (boite / ".cache").write_text("x")
        self.serveur = ThreadingHTTPServer(("127.0.0.1", 0), fabrique_gestionnaire(self.dossier, JETON))
        self.port = self.serveur.server_address[1]
        threading.Thread(target=self.serveur.serve_forever, daemon=True).start()

    def tearDown(self):
        self.serveur.shutdown()
        self.serveur.server_close()
        self.racine.cleanup()

    def test_liste_les_fichiers_a_envoyer_sans_les_fichiers_caches(self):
        reponse = demande(self.port, "/boite?appli=jalon")
        self.assertEqual(
            json.loads(reponse.read()), [{"nom": "releve mars.csv", "taille": 4}]
        )
        self.assertEqual([f.name for f in fichiers_a_envoyer(self.dossier, "jalon")], ["releve mars.csv"])
        self.assertEqual(fichiers_a_envoyer(self.dossier, "autre"), [])

    def test_les_sous_dossiers_se_listent_se_servent_et_se_rangent(self):
        boite = self.dossier / "jalon" / "a-envoyer"
        (boite / "Impots" / "2026").mkdir(parents=True)
        (boite / "Impots" / "2026" / "avis.pdf").write_bytes(b"pdf")
        (boite / ".prive").mkdir()
        (boite / ".prive" / "x.pdf").write_bytes(b"x")
        noms = [e["nom"] for e in json.loads(demande(self.port, "/boite?appli=jalon").read())]
        self.assertEqual(noms, ["Impots/2026/avis.pdf", "releve mars.csv"])
        reponse = demande(self.port, "/boite/fichier?appli=jalon&nom=Impots%2F2026%2Favis.pdf")
        self.assertEqual(reponse.read(), b"pdf")
        reponse = demande(
            self.port, "/boite/traite?appli=jalon&nom=Impots%2F2026%2Favis.pdf", pMethode="POST"
        )
        self.assertEqual(reponse.status, 200)
        rangee = list((self.dossier / "jalon" / "historique").glob("*/Impots/2026/avis.pdf"))
        self.assertEqual(len(rangee), 1)
        self.assertFalse((boite / "Impots" / "2026" / "avis.pdf").exists())

    def test_un_lien_symbolique_n_est_pas_servi(self):
        boite = self.dossier / "jalon" / "a-envoyer"
        secret = self.dossier / "secret.txt"
        secret.write_text("secret", encoding="utf-8")
        try:
            (boite / "lien.txt").symlink_to(secret)
        except OSError:
            self.skipTest("liens symboliques indisponibles")
        noms = [e["nom"] for e in json.loads(demande(self.port, "/boite?appli=jalon").read())]
        self.assertNotIn("lien.txt", noms)

    def test_donne_un_fichier_de_la_liste(self):
        reponse = demande(self.port, "/boite/fichier?appli=jalon&nom=releve%20mars.csv")
        self.assertEqual(reponse.read(), b"a;b\n")

    def test_refuse_un_nom_hors_de_la_liste_ou_un_chemin(self):
        for nom in ("..%2F..%2Fsecret", ".cache", "absent.csv"):
            with self.assertRaises(urllib.error.HTTPError) as erreur:
                demande(self.port, f"/boite/fichier?appli=jalon&nom={nom}")
            self.assertEqual(erreur.exception.code, 404)

    def test_un_fichier_range_passe_dans_l_historique_du_jour(self):
        reponse = demande(
            self.port, "/boite/traite?appli=jalon&nom=releve%20mars.csv", pMethode="POST"
        )
        self.assertEqual(reponse.status, 200)
        self.assertEqual(fichiers_a_envoyer(self.dossier, "jalon"), [])
        ranges = list((self.dossier / "jalon" / "historique").glob("*/releve mars.csv"))
        self.assertEqual(len(ranges), 1)
        self.assertEqual(ranges[0].read_text(encoding="utf-8"), "a;b\n")

    def test_l_historique_n_ecrase_jamais_un_fichier_du_meme_nom(self):
        boite = self.dossier / "jalon" / "a-envoyer"
        jour = date(2026, 12, 29)
        self.assertIsNotNone(archiver_fichier(self.dossier, "jalon", "releve mars.csv", jour))
        (boite / "releve mars.csv").write_text("c;d\n", encoding="utf-8")
        seconde = archiver_fichier(self.dossier, "jalon", "releve mars.csv", jour)
        self.assertEqual(seconde.name, "releve mars (2).csv")
        self.assertEqual(seconde.parent.name, "2026-12-29")
        self.assertEqual(
            (seconde.parent / "releve mars.csv").read_text(encoding="utf-8"), "a;b\n"
        )

    def test_l_historique_refuse_un_nom_hors_de_la_boite(self):
        for nom in ("../../secret", ".cache", "absent.csv", ""):
            self.assertIsNone(archiver_fichier(self.dossier, "jalon", nom, date(2026, 12, 29)))
            with self.assertRaises(urllib.error.HTTPError) as erreur:
                demande(self.port, f"/boite/traite?appli=jalon&nom={nom}", pMethode="POST")
            self.assertEqual(erreur.exception.code, 404)

    def test_l_historique_exige_le_jeton(self):
        with self.assertRaises(urllib.error.HTTPError) as erreur:
            demande(self.port, "/boite/traite?appli=jalon&nom=releve%20mars.csv", "", "POST")
        self.assertEqual(erreur.exception.code, 401)
        self.assertEqual(len(fichiers_a_envoyer(self.dossier, "jalon")), 1)

    def test_exige_le_jeton(self):
        for jeton in ("", "mauvais"):
            with self.assertRaises(urllib.error.HTTPError) as erreur:
                demande(self.port, "/boite?appli=jalon", jeton)
            self.assertEqual(erreur.exception.code, 401)

    def test_chemin_inconnu(self):
        with self.assertRaises(urllib.error.HTTPError) as erreur:
            demande(self.port, "/autre")
        self.assertEqual(erreur.exception.code, 404)

    def test_refuse_une_machine_hors_du_reseau_prive(self):
        self.assertTrue(adresse_privee("192.168.1.20"))
        self.assertFalse(adresse_privee("8.8.8.8"))


if __name__ == "__main__":
    unittest.main()
