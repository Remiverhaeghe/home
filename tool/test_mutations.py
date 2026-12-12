import unittest

from mutations import candidates, mutate, test_path
from pathlib import Path


class TestMutations(unittest.TestCase):
    def test_une_comparaison_est_trouvee_et_changee(self):
        vSource = "bool f(int a) => a >= 3;\n"
        vFound = candidates(vSource)

        self.assertEqual(vFound[0][1], ">=")
        self.assertEqual(mutate(vSource, vFound[0]), "bool f(int a) => a < 3;\n")

    def test_commentaires_et_textes_sont_ignores(self):
        self.assertEqual(candidates("// a >= b\n"), [])
        self.assertEqual(candidates("var t = 'a >= b';\n"), [])

    def test_chemin_du_test(self):
        self.assertEqual(
            test_path(Path("lib/logic/heat_up.dart")), Path("test/logic/heat_up_test.dart")
        )


if __name__ == "__main__":
    unittest.main()
