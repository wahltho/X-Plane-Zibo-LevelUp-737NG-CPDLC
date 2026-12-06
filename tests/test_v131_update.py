"""Exercise the frozen 1.3.1 source installer, never a synthesized receipt."""
import io
import os
from pathlib import Path
import subprocess
import tarfile
import tempfile
import unittest

from tests import test_v130_update as predecessor


class FrozenV131UpdateTests(predecessor.PublishedV130UpdateTests):
    @classmethod
    def setUpClass(cls):
        required = ("ZIBO_40535_ROOT", "LEVELUP_V2S150_ROOT", "LEVELUP_V2S151C_ROOT")
        missing = [key for key in required if not os.environ.get(key)]
        if missing:
            raise unittest.SkipTest("Frozen 1.3.1 source-upgrade inputs missing: " + ", ".join(missing))
        cls.temp = tempfile.TemporaryDirectory(prefix="cpdlc-v131-", dir=os.environ.get("CPDLC_TEST_TMP"))
        cls.addClassCleanup(cls.temp.cleanup)
        archive = subprocess.run(
            ["git", "archive", "866ed808d37f62e622d0745ac04c239b4d1fdd5c"],
            cwd=predecessor.ROOT, capture_output=True, check=True,
        ).stdout
        with tarfile.open(fileobj=io.BytesIO(archive)) as bundle:
            bundle.extractall(cls.temp.name, filter="data")
        cls.old_installer = Path(cls.temp.name) / "z_Install.py"
