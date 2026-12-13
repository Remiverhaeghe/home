import unittest

from couverture_dossiers import couverture_par_dossier, pourcentage, tableau

LCOV = """SF:lib/logic/a.dart
DA:1,1
DA:2,0
end_of_record
SF:lib/ui/b.dart
DA:1,3
end_of_record
SF:lib/ui/c.dart
DA:1,0
DA:2,0
end_of_record
"""


class TestCouvertureDossiers(unittest.TestCase):
    def test_lignes_comptees_par_dossier(self):
        vDossiers = couverture_par_dossier(LCOV)

        self.assertEqual(vDossiers["lib/logic"], (1, 2))
        self.assertEqual(vDossiers["lib/ui"], (1, 3))

    def test_pourcentage_sans_ligne(self):
        self.assertEqual(pourcentage(0, 0), 100.0)

    def test_tableau_du_moins_couvert_au_plus_couvert(self):
        vLignes = tableau(couverture_par_dossier(LCOV))

        self.assertTrue(vLignes[0].startswith("lib/ui"))
        self.assertTrue(vLignes[1].startswith("lib/logic"))


if __name__ == "__main__":
    unittest.main()
