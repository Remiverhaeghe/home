import json
import tempfile
import unittest
from pathlib import Path

import resumer_depots as r


class ResumeTest(unittest.TestCase):
    def test_dossier_vide(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(r.resume(Path(d)), "Aucun dépôt trouvé.")

    def test_releves_par_capteur(self):
        contenu = json.dumps(
            {
                "sensors": [
                    {"name": "Salon", "readings": [{"at": "2026-12-02T10:00"}, {"at": "2026-12-01T10:00"}]},
                    {"name": "Cave", "readings": []},
                ]
            }
        )
        self.assertEqual(
            r.releves(contenu),
            ["Salon : 2 relevés, du 2026-12-01 au 2026-12-02", "Cave : aucun relevé"],
        )
        self.assertEqual(r.releves("pas du json"), ["fichier d'échange illisible"])

    def test_sauvegarde(self):
        contenu = json.dumps({"createdAt": "2026-12-05", "files": {"notes.json": "{}"}})
        self.assertEqual(r.sauvegarde(contenu), ["créée le 2026-12-05", "notes.json : 2 caractères"])
        self.assertEqual(r.sauvegarde("[]"), ["sauvegarde illisible"])

    def test_trames_comptees_par_operation(self):
        texte = "capteur : TP357S\ntrames : 3\na7 01\na7 02\na6 01\n"
        lignes = r.trames(texte)
        self.assertEqual(lignes[-1], "opérations : a6 ×1, a7 ×2")
        self.assertIn("capteur : TP357S", lignes)

    def test_le_plus_recent_est_lu(self):
        with tempfile.TemporaryDirectory() as d:
            dossier = Path(d)
            (dossier / "journal-erreurs-20261201.txt").write_text("vieux\n")
            (dossier / "journal-erreurs-20261205.txt").write_text("récent\n")
            sortie = r.resume(dossier)
        self.assertIn("récent", sortie)
        self.assertNotIn("vieux", sortie)


if __name__ == "__main__":
    unittest.main()
