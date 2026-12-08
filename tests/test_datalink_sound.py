"""Bounded LevelUp sound delta and fail-closed standalone ownership."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from patchlib import PatchError, apply_operation, remove_operation
from tools.make_patch_payloads import make_levelup_sound_patch
from tests.test_acars_annunciator import FMS, snapshot
import z_Install as installer

ROOT = Path(__file__).resolve().parents[1]
PAYLOAD = ROOT / "patches/LevelUp.datalink-sound.json"


class DatalinkSoundTests(unittest.TestCase):
    def test_exact_reversible_delta_rejects_ambiguous_or_modified_blocks(self):
        spec = json.loads(PAYLOAD.read_bytes())
        old, new = (spec["replacements"][0][k] for k in ("oldLines", "newLines"))
        self.assertEqual(spec, make_levelup_sound_patch(old))
        for eol in ("\n", "\r\n"):
            data = (eol.join(["-- foreign prefix", *old, "-- foreign suffix"]) + eol).encode()
            patched = apply_operation(data, spec["format"], spec)
            self.assertEqual(patched, apply_operation(patched, spec["format"], spec))
            self.assertEqual(data, remove_operation(patched, spec["format"], spec))
        for lines in (old + old, new + new, old + new,
                      [s.replace("B738DR_ding_dong)", "0)") for s in new], new[:-1]):
            with self.subTest(lines=len(lines)):
                for operation in (apply_operation, remove_operation):
                    with self.assertRaises(PatchError):
                        operation(("\n".join(lines) + "\n").encode(), spec["format"], spec)
        for lines in ([], old + old):
            with self.assertRaises(RuntimeError): make_levelup_sound_patch(lines)

    def test_all_five_native_sound_attachments_have_one_existing_consumer(self):
        if not os.environ.get("LEVELUP_V2S151C_ROOT"):
            self.skipTest("Set preserved LevelUp S1.51C root")
        root = Path(os.environ["LEVELUP_V2S151C_ROOT"]) / "fmod"
        for acf in installer.LEVELUP_ACFS:
            text = (root / Path(acf).with_suffix(".snd")).read_text()
            attachments = [b.split("END_SOUND_ATTACHMENT", 1)[0]
                           for b in text.split("BEGIN_SOUND_ATTACHMENT")[1:]]
            matches = [b for b in attachments if "EVENT_NAME /b737ng/equipment/alerts/fms_ding\n" in b]
            self.assertEqual(1, len(matches), acf)
            self.assertIn("EVENT_START_COND laminar/B738/fmod/fms_message == 1", matches[0])
            self.assertNotIn("EVENT_POLYPHONIC", matches[0])
            self.assertNotIn("laminar/B738/fmod/ding_dong", text)

    def test_tampered_sound_output_denies_install_and_uninstall_without_writes(self):
        if not os.environ.get("LEVELUP_V2S151C_ROOT"):
            self.skipTest("Set preserved LevelUp S1.51C root")
        source = Path(os.environ["LEVELUP_V2S151C_ROOT"])
        for duplicate in (False, True):
            with self.subTest(duplicate=duplicate), tempfile.TemporaryDirectory() as name:
                root = Path(name)
                paths = [FMS, *installer.LEVELUP_ACFS, *installer.ATC_IMAGES, *installer.ACARS_IMAGES, *installer.SOUND_PATHS[:-1]]
                for relative in paths:
                    dest = root / relative
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(source / relative, dest)
                def cli(action, code):
                    r = subprocess.run([sys.executable, str(ROOT / "z_Install.py"), action,
                                        "--aircraft-root", str(root)], capture_output=True, text=True, timeout=180)
                    self.assertEqual(code, r.returncode, r.stdout + r.stderr)
                cli("install", 0)
                path = root / installer.SOUND_PATHS[2]
                if duplicate:
                    block = json.loads((ROOT / "patches/LevelUp.datalink-737_80NG.json").read_bytes())["replacements"][0]["newLines"]
                    path.write_bytes(path.read_bytes() + ("\n" + "\n".join(block) + "\n").encode())
                else:
                    path.write_bytes(path.read_bytes().replace(b"laminar/B738/fmod/ding_dong == 1",
                                                             b"laminar/B738/fmod/ding_dong == 0"))
                before = snapshot(root)
                for action in ("install", "uninstall"):
                    cli(action, 1)
                    self.assertEqual(before, snapshot(root), "Aircraft, receipts and backups retain bytes, mtimes and modes")


if __name__ == "__main__": unittest.main()
