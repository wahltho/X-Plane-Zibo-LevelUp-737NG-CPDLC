"""Use the frozen public 1.3.0 installer, not a reconstruction of its state."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import zipfile

from patchlib import load_json

ROOT = Path(__file__).resolve().parents[1]
FMS = "plugins/xlua/scripts/B738.a_fms/B738.a_fms.lua"
V130_SHA = "59dcd17c0558802b6645079a2a57a2b0b6163ed619ecbfb1e55e049fdbaf73eb"


class PublishedV130UpdateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        required = ("CPDLC_V130_ARCHIVE", "ZIBO_40535_ROOT", "LEVELUP_V2S150_ROOT", "LEVELUP_V2S151C_ROOT")
        missing = [key for key in required if not os.environ.get(key)]
        if missing:
            message = "Published-upgrade inputs missing: " + ", ".join(missing)
            if os.environ.get("CPDLC_STARTUP_REQUIRED") == "1":
                raise AssertionError(message)
            raise unittest.SkipTest(message)
        archive = Path(os.environ["CPDLC_V130_ARCHIVE"])
        if hashlib.sha256(archive.read_bytes()).hexdigest() != V130_SHA:
            raise AssertionError("Not the frozen published CPDLC 1.3.0 archive")
        cls.temp = tempfile.TemporaryDirectory(prefix="cpdlc-v130-", dir=os.environ.get("CPDLC_TEST_TMP"))
        cls.addClassCleanup(cls.temp.cleanup)
        with zipfile.ZipFile(archive) as bundle:
            bundle.extractall(cls.temp.name)
        cls.old_installer = next(Path(cls.temp.name).rglob("z_Install.py"))

    def run_installer(self, installer, aircraft, action, success=True):
        result = subprocess.run([sys.executable, str(installer), action, "--aircraft-root", str(aircraft)],
                                capture_output=True, text=True, timeout=120)
        self.assertEqual(0 if success else 1, result.returncode, result.stdout + result.stderr)
        return result

    def test_published_update_retains_original_backup_and_unrelated_edits(self):
        for variable in ("ZIBO_40535_ROOT", "LEVELUP_V2S150_ROOT", "LEVELUP_V2S151C_ROOT"):
            with self.subTest(baseline=variable), tempfile.TemporaryDirectory(
                prefix="cpdlc-upgrade-", dir=os.environ.get("CPDLC_TEST_TMP")
            ) as name:
                aircraft = Path(name)
                active = aircraft / FMS
                active.parent.mkdir(parents=True)
                original = (Path(os.environ[variable]) / FMS).read_bytes()
                active.write_bytes(original)
                upstream = Path(os.environ[variable])
                for source in list(upstream.glob("*.acf")) + list((upstream / "cockpit_3d/generic/EICAS").glob("atc_message*.png")):
                    destination = aircraft / source.relative_to(upstream)
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(source, destination)
                self.run_installer(self.old_installer, aircraft, "install")
                state_path = aircraft / ".zibo-cpdlc-patch/state.json"
                before = load_json(state_path)
                backup = aircraft / before["backupRelativePath"] / FMS
                self.assertEqual(original, backup.read_bytes())
                extra = b"\r\n-- unrelated edit retained during migration\r\n"
                active.write_bytes(active.read_bytes() + extra)
                self.run_installer(ROOT / "z_Install.py", aircraft, "check")
                self.run_installer(ROOT / "z_Install.py", aircraft, "install")
                updated = active.read_bytes()
                self.assertIn(b'raw_table("cpdlc_dual")', updated)
                self.assertLess(updated.index(b'raw_table("cpdlc_dual")'),
                                updated.index(b"-- BEGIN CPDLC PATCH DUAL NATIVE MODULE"))
                after = load_json(state_path)
                self.assertEqual("1.3.3", after["packageVersion"])
                self.assertEqual(before["backupRelativePath"], after["backupRelativePath"])
                self.assertEqual(before["files"][0]["originalSha256"], after["files"][0]["originalSha256"])
                self.assertEqual(original, backup.read_bytes())
                self.assertTrue(updated.endswith(extra))
                self.run_installer(ROOT / "z_Install.py", aircraft, "verify")
                self.run_installer(ROOT / "z_Install.py", aircraft, "install")
                self.assertEqual(updated, active.read_bytes())
                self.run_installer(ROOT / "z_Install.py", aircraft, "uninstall")
                self.assertEqual(original + extra, active.read_bytes())

    def test_modified_published_block_stays_blocked(self):
        for marker in (b"-- BEGIN CPDLC PATCH DUAL SHARED MODULE",
                       b"-- BEGIN CPDLC PATCH DUAL UI MODULE",
                       b"-- BEGIN CPDLC PATCH DUAL PROTOCOL MODULE"):
            with self.subTest(module=marker.decode()), tempfile.TemporaryDirectory(
                prefix="cpdlc-v130-blocked-", dir=os.environ.get("CPDLC_TEST_TMP")
            ) as name:
                aircraft = Path(name)
                active = aircraft / FMS
                active.parent.mkdir(parents=True)
                shutil.copy2(Path(os.environ["ZIBO_40535_ROOT"]) / FMS, active)
                shutil.copy2(Path(os.environ["ZIBO_40535_ROOT"]) / "b738.acf", aircraft / "b738.acf")
                self.run_installer(self.old_installer, aircraft, "install")
                source = active.read_bytes()
                self.assertEqual(1, source.count(marker))
                active.write_bytes(source.replace(marker, marker + b"\r\n-- changed owned block"))
                before = {p.relative_to(aircraft): p.read_bytes() for p in aircraft.rglob("*") if p.is_file()}
                self.run_installer(ROOT / "z_Install.py", aircraft, "install", success=False)
                self.assertEqual(before, {p.relative_to(aircraft): p.read_bytes() for p in aircraft.rglob("*") if p.is_file()})
