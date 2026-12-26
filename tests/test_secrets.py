from pathlib import Path
from tempfile import TemporaryDirectory
from unittest import TestCase

from scripts.check_secrets import suspicious


class SecretTests(TestCase):
    def test_tracked_content(self):
        with TemporaryDirectory() as folder:
            path = Path(folder) / "sample"
            for data in ["ghp_" + "X"*36, "github_pat_" + "A"*82, "AKIA" + "B"*16,
                         "-----BEGIN " + "RSA PRIVATE KEY-----"]:
                with self.subTest(kind=data[:4]):
                    path.write_text(data)
                    self.assertTrue(suspicious(path))
            path.write_text("use the existing certificate store")
            self.assertFalse(suspicious(path))
            self.assertTrue(suspicious(path.with_suffix(".PFX")))
