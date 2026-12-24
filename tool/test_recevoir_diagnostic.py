import json
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer
from pathlib import Path

from recevoir_diagnostic import adresse_privee, fabrique_gestionnaire, fichiers_a_envoyer

JETON = "jeton-de-test"


def demande(pPort: int, pChemin: str, pJeton: str = JETON):
    requete = urllib.request.Request(f"http://127.0.0.1:{pPort}{pChemin}")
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

    def test_donne_un_fichier_de_la_liste(self):
        reponse = demande(self.port, "/boite/fichier?appli=jalon&nom=releve%20mars.csv")
        self.assertEqual(reponse.read(), b"a;b\n")

    def test_refuse_un_nom_hors_de_la_liste_ou_un_chemin(self):
        for nom in ("..%2F..%2Fsecret", ".cache", "absent.csv"):
            with self.assertRaises(urllib.error.HTTPError) as erreur:
                demande(self.port, f"/boite/fichier?appli=jalon&nom={nom}")
            self.assertEqual(erreur.exception.code, 404)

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
