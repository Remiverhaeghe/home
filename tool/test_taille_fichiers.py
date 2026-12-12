import tempfile
import unittest
from pathlib import Path

from taille_fichiers import trop_longs


class TailleFichiersTest(unittest.TestCase):
    def test_signale_seulement_les_fichiers_trop_longs(self):
        with tempfile.TemporaryDirectory() as vRacine:
            (Path(vRacine) / "lib").mkdir()
            (Path(vRacine) / "lib" / "court.dart").write_text("a\n" * 10)
            (Path(vRacine) / "lib" / "long.dart").write_text("a\n" * 12)

            self.assertEqual(trop_longs(vRacine, pLimite=11), [(12, "lib/long.dart")])

    def test_ignore_les_fichiers_generes_et_les_autres_types(self):
        with tempfile.TemporaryDirectory() as vRacine:
            (Path(vRacine) / "lib" / "l10n" / "gen").mkdir(parents=True)
            (Path(vRacine) / "lib" / "l10n" / "gen" / "x.dart").write_text("a\n" * 50)
            (Path(vRacine) / "lib" / "donnees.json").write_text("a\n" * 50)

            self.assertEqual(trop_longs(vRacine, pLimite=10), [])


if __name__ == "__main__":
    unittest.main()
